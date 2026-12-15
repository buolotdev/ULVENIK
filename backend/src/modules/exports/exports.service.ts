import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AccountRole,
  EntitlementTier,
  ExportJobStatus,
  HealthRecordCategory,
  LibraryItemKind,
  MediaFileType,
  Prisma,
  SessionType,
  SkillExerciseKind,
} from '@prisma/client';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import {
  buildPaginatedResult,
  PaginationQueryDto,
} from '../../common/dto/pagination.dto';
import { StorageService } from '../../common/storage/storage.service';
import { PrismaService } from '../../database/prisma.service';
import { QueuesService } from '../workers/queues.service';
import { CreateExportJobDto, ExportCategory } from './dto/export.dto';
import { ExportGeneratorService } from './export-generator.service';

const EXPORT_DOWNLOAD_TTL_DAYS = 7;

@Injectable()
export class ExportsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly queues: QueuesService,
    private readonly generator: ExportGeneratorService,
    private readonly audit: AuditService,
  ) {}

  async createJob(
    user: AuthenticatedUser,
    dto: CreateExportJobDto,
    ipAddress?: string,
  ) {
    // Gate pack-specific export categories server-side
    if (
      dto.categories.includes('competitions') &&
      user.role !== AccountRole.ADMIN &&
      !user.entitlements.includes(EntitlementTier.SPORT_PACK)
    ) {
      throw new ForbiddenException({
        error_code: 'SPORT_PACK_REQUIRED',
        message: 'Sport Pack entitlement is required to export competition data.',
      });
    }

    if (
      dto.categories.includes('trainer_data') &&
      user.role !== AccountRole.ADMIN &&
      !user.entitlements.includes(EntitlementTier.TRAINER_PACK)
    ) {
      throw new ForbiddenException({
        error_code: 'TRAINER_PACK_REQUIRED',
        message: 'Trainer Pack entitlement is required to export trainer data.',
      });
    }

    const job = await this.prisma.dataExportJob.create({
      data: {
        ownerUserId: user.userId,
        format: dto.format,
        categories: dto.categories as unknown as Prisma.InputJsonValue,
        dateFrom: dto.dateFrom ? new Date(dto.dateFrom) : null,
        dateTo: dto.dateTo ? new Date(dto.dateTo) : null,
        mediaQuality: dto.mediaQuality,
        isPasswordEncrypted: Boolean(dto.exportPassword),
        status: ExportJobStatus.QUEUED,
      },
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'DATA_EXPORT_REQUESTED',
      resourceType: 'data_export_job',
      resourceId: job.id,
      deviceId: user.deviceId,
      ipAddress,
      metadata: {
        format: dto.format,
        category_count: dto.categories.length,
        password_encrypted: Boolean(dto.exportPassword),
      },
    });

    const queueJobId = await this.queues.enqueueDataExport({
      exportJobId: job.id,
      ownerUserId: user.userId,
      exportPassword: dto.exportPassword,
    });

    return {
      ...this.serializeJob(job),
      queue_job_id: queueJobId,
    };
  }

  async listJobs(user: AuthenticatedUser, query: PaginationQueryDto) {
    const where: Prisma.DataExportJobWhereInput = { ownerUserId: user.userId };
    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.dataExportJob.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take: query.limit,
      }),
      this.prisma.dataExportJob.count({ where }),
    ]);

    return buildPaginatedResult(
      items.map((j) => this.serializeJob(j)),
      total,
      query.page,
      query.limit,
    );
  }

  async getDownloadUrl(user: AuthenticatedUser, jobId: string) {
    const job = await this.prisma.dataExportJob.findFirst({
      where: { id: jobId, ownerUserId: user.userId },
    });
    if (!job) {
      throw new NotFoundException({
        error_code: 'EXPORT_JOB_NOT_FOUND',
        message: 'Export job not found.',
      });
    }

    if (job.status !== ExportJobStatus.READY || !job.outputStorageKey) {
      throw new BadRequestException({
        error_code: 'EXPORT_NOT_READY',
        message: `Export job is currently ${job.status}.`,
      });
    }

    if (job.expiresAt && job.expiresAt < new Date()) {
      throw new BadRequestException({
        error_code: 'EXPORT_EXPIRED',
        message: 'This export download link has expired. Please request a new export.',
      });
    }

    const ext = job.outputStorageKey.split('.').slice(1).join('.') || 'zip';
    const downloadUrl = await this.storage.getPresignedGetUrl(
      job.outputStorageKey,
      600,
      `ulvenik-export-${job.id.slice(0, 8)}.${ext}`,
    );

    return {
      export_job_id: job.id,
      download_url: downloadUrl,
      expires_in_seconds: 600,
      file_size_bytes: Number(job.fileSizeBytes ?? 0),
      is_password_encrypted: job.isPasswordEncrypted,
    };
  }

  /**
   * Invoked by the BullMQ Data Export Worker to compile, optionally AES-encrypt,
   * upload to private S3, and notify the user on completion.
   */
  async executeExportJob(exportJobId: string, exportPassword?: string) {
    const job = await this.prisma.dataExportJob.findUnique({
      where: { id: exportJobId },
    });
    if (!job) return;

    await this.prisma.dataExportJob.update({
      where: { id: job.id },
      data: { status: ExportJobStatus.PROCESSING },
    });

    try {
      const categories = Array.isArray(job.categories)
        ? (job.categories as ExportCategory[])
        : [];
      const dataset = await this.collectCategories(
        job.ownerUserId,
        categories,
        job.dateFrom ?? undefined,
        job.dateTo ?? undefined,
      );

      const artifact = await this.generator.generate({
        format: job.format,
        dataset,
        exportPassword,
        meta: {
          export_id: job.id,
          generated_at: new Date().toISOString(),
          format: job.format,
          media_quality: job.mediaQuality,
          password_encrypted: Boolean(exportPassword),
        },
      });

      const storageKey = this.storage.buildExportKey(
        job.ownerUserId,
        job.id,
        artifact.extension,
      );
      await this.storage.putBuffer(
        storageKey,
        artifact.buffer,
        artifact.contentType,
      );

      const now = new Date();
      const expiresAt = new Date(
        now.getTime() + EXPORT_DOWNLOAD_TTL_DAYS * 24 * 60 * 60 * 1000,
      );

      await this.prisma.dataExportJob.update({
        where: { id: job.id },
        data: {
          status: ExportJobStatus.READY,
          outputStorageKey: storageKey,
          fileSizeBytes: BigInt(artifact.buffer.length),
          completedAt: now,
          expiresAt,
        },
      });

      await this.prisma.notification.create({
        data: {
          ownerUserId: job.ownerUserId,
          category: 'export',
          title: 'Your ULVENIK data export is ready',
          body: `Your ${job.format} export has finished processing and is ready to download for ${EXPORT_DOWNLOAD_TTL_DAYS} days.`,
          payload: { exportJobId: job.id },
          deliveryState: 'PENDING',
        },
      });
    } catch (err) {
      await this.prisma.dataExportJob.update({
        where: { id: job.id },
        data: { status: ExportJobStatus.FAILED },
      });
      throw err;
    }
  }

  private async collectCategories(
    userId: string,
    categories: ExportCategory[],
    dateFrom?: Date,
    dateTo?: Date,
  ): Promise<Record<string, unknown[]>> {
    const out: Record<string, unknown[]> = {};
    const dateFilter =
      dateFrom || dateTo
        ? {
            ...(dateFrom ? { gte: dateFrom } : {}),
            ...(dateTo ? { lte: dateTo } : {}),
          }
        : undefined;

    for (const cat of categories) {
      switch (cat) {
        case 'account': {
          const acc = await this.prisma.account.findUnique({
            where: { id: userId },
            select: {
              id: true,
              email: true,
              emailVerified: true,
              firstName: true,
              lastName: true,
              displayName: true,
              preferences: true,
              notificationPrefs: true,
              createdAt: true,
            },
          });
          out[cat] = acc ? [acc] : [];
          break;
        }
        case 'dog_profiles':
          out[cat] = await this.prisma.dog.findMany({
            where: { ownerUserId: userId, isDeleted: false },
          });
          break;
        case 'training':
          out[cat] = await this.prisma.session.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              sessionType: SessionType.TRAINING,
              ...(dateFilter ? { sessionDate: dateFilter } : {}),
            },
          });
          break;
        case 'sc':
          out[cat] = await this.prisma.session.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              sessionType: SessionType.SC,
              ...(dateFilter ? { sessionDate: dateFilter } : {}),
            },
          });
          break;
        case 'timeline':
          out[cat] = await this.prisma.timelineEvent.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              ...(dateFilter ? { timelineDate: dateFilter } : {}),
            },
          });
          break;
        case 'goals':
          out[cat] = await this.prisma.goal.findMany({
            where: { ownerUserId: userId, isDeleted: false },
          });
          break;
        case 'stats':
          out[cat] = await this.prisma.statisticCache.findMany({
            where: { ownerUserId: userId },
          });
          break;
        case 'health':
          out[cat] = await this.prisma.healthRecord.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              ...(dateFilter ? { recordedAt: dateFilter } : {}),
            },
          });
          break;
        case 'medications':
        case 'vaccinations':
        case 'allergies':
        case 'injuries':
        case 'weight':
        case 'vet': {
          const map: Record<string, HealthRecordCategory> = {
            medications: HealthRecordCategory.MEDICATION,
            vaccinations: HealthRecordCategory.VACCINATION,
            allergies: HealthRecordCategory.ALLERGY,
            injuries: HealthRecordCategory.INJURY,
            weight: HealthRecordCategory.WEIGHT,
            vet: HealthRecordCategory.VET_VISIT,
          };
          out[cat] = await this.prisma.healthRecord.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              category: map[cat],
              ...(dateFilter ? { recordedAt: dateFilter } : {}),
            },
          });
          break;
        }
        case 'competitions':
          out[cat] = await this.prisma.competition.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              ...(dateFilter ? { competitionDate: dateFilter } : {}),
            },
          });
          break;
        case 'trainer_data':
          out[cat] = await this.prisma.trainerClient.findMany({
            where: { ownerUserId: userId, isDeleted: false },
            include: { homeworks: true, privateNotes: true },
          });
          break;
        case 'photos':
        case 'videos':
        case 'documents': {
          const mediaMap: Record<string, MediaFileType> = {
            photos: MediaFileType.PHOTO,
            videos: MediaFileType.VIDEO,
            documents: MediaFileType.DOCUMENT,
          };
          out[cat] = await this.prisma.media.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              fileType: mediaMap[cat],
            },
          });
          break;
        }
        case 'notes':
          out[cat] = await this.prisma.milestone.findMany({
            where: { ownerUserId: userId, isDeleted: false },
          });
          break;
        case 'equipment':
          out[cat] = await this.prisma.libraryItem.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              kind: LibraryItemKind.EQUIPMENT,
            },
          });
          break;
        case 'rewards':
          out[cat] = await this.prisma.libraryItem.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              kind: LibraryItemKind.REWARD,
            },
          });
          break;
        case 'custom_skills':
          out[cat] = await this.prisma.skillExercise.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              kind: SkillExerciseKind.SKILL,
            },
          });
          break;
        case 'custom_exercises':
          out[cat] = await this.prisma.skillExercise.findMany({
            where: {
              ownerUserId: userId,
              isDeleted: false,
              kind: SkillExerciseKind.EXERCISE,
            },
          });
          break;
        case 'calendar_reminders':
          out[cat] = await this.prisma.healthReminder.findMany({
            where: { ownerUserId: userId, isDeleted: false },
          });
          break;
      }
    }

    return out;
  }

  private serializeJob(job: Record<string, unknown>) {
    return {
      ...job,
      fileSizeBytes:
        job.fileSizeBytes !== null && job.fileSizeBytes !== undefined
          ? Number(job.fileSizeBytes)
          : null,
    };
  }
}
