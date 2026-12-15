import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import {
  ExportJobStatus,
  GoalStatus,
  MediaUploadStatus,
  Prisma,
} from '@prisma/client';
import { Job, Worker } from 'bullmq';
import { AuditService } from '../../common/audit/audit.service';
import { StorageService } from '../../common/storage/storage.service';
import { PrismaService } from '../../database/prisma.service';
import { ExportsService } from '../exports/exports.service';
import {
  DataExportJobData,
  MediaProcessJobData,
  QUEUE_NAMES,
  QueuesService,
  StatsRebuildJobData,
} from './queues.service';

/**
 * Background worker processors for scalable asynchronous execution (Backend Part 5 p. 15 & Part 6):
 *  - Media processing (EXIF/thumbnail/transcoding hook -> READY)
 *  - Data export generation (PDF/CSV/JSON/ZIP + optional AES encryption)
 *  - Derived statistics cache rebuild (always rebuildable from sessions & goals)
 *  - Soft-delete retention purge sweeps (S3 blobs + expired rows + audit logs)
 */
@Injectable()
export class WorkersService implements OnModuleDestroy {
  private readonly logger = new Logger(WorkersService.name);
  private readonly workers: Worker[] = [];

  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly queues: QueuesService,
    private readonly exportsService: ExportsService,
    private readonly audit: AuditService,
  ) {}

  startAllWorkers() {
    const connection = this.queues.getConnectionOptions();

    const mediaWorker = new Worker<MediaProcessJobData>(
      QUEUE_NAMES.MEDIA_PROCESSING,
      (job) => this.handleMediaProcessing(job),
      { connection, concurrency: 4 },
    );

    const exportWorker = new Worker<DataExportJobData>(
      QUEUE_NAMES.DATA_EXPORTS,
      (job) => this.handleDataExport(job),
      { connection, concurrency: 2 },
    );

    const statsWorker = new Worker<StatsRebuildJobData>(
      QUEUE_NAMES.STATISTICS_REBUILD,
      (job) => this.handleStatsRebuild(job),
      { connection, concurrency: 5 },
    );

    const purgeWorker = new Worker(
      QUEUE_NAMES.RETENTION_PURGE,
      () => this.runRetentionPurgeSweep(),
      { connection, concurrency: 1 },
    );

    this.workers.push(mediaWorker, exportWorker, statsWorker, purgeWorker);
    this.logger.log('Started all 4 ULVENIK BullMQ background workers');
  }

  async handleMediaProcessing(job: Job<MediaProcessJobData>) {
    const { mediaId, cloudStorageKey } = job.data;
    const media = await this.prisma.media.findUnique({ where: { id: mediaId } });
    if (!media || media.isDeleted) return;

    const head = await this.storage.headObject(cloudStorageKey);
    if (!head) {
      await this.prisma.media.update({
        where: { id: mediaId },
        data: { uploadStatus: MediaUploadStatus.FAILED },
      });
      return;
    }

    // Hook point for Sharp (EXIF orientation fix + WebP thumbnail) & FFmpeg (video transcode + poster frame)
    await this.prisma.media.update({
      where: { id: mediaId },
      data: {
        uploadStatus: MediaUploadStatus.READY,
        fileSizeBytes: BigInt(head.contentLength || Number(media.fileSizeBytes)),
      },
    });
  }

  async handleDataExport(job: Job<DataExportJobData>) {
    await this.exportsService.executeExportJob(
      job.data.exportJobId,
      job.data.exportPassword,
    );
  }

  /**
   * Rebuilds derived statistics caches strictly from authoritative Sessions & Goals (Backend Part 2 p. 10).
   */
  async handleStatsRebuild(job: Job<StatsRebuildJobData>) {
    const { ownerUserId, dogId } = job.data;

    const sessionWhere: Prisma.SessionWhereInput = {
      ownerUserId,
      isDeleted: false,
      isDraft: false,
      ...(dogId ? { dogId } : {}),
    };

    const [sessionAgg, completedGoals, activeGoals] = await Promise.all([
      this.prisma.session.aggregate({
        where: sessionWhere,
        _count: { id: true },
        _sum: { durationMinutes: true },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId,
          isDeleted: false,
          status: GoalStatus.COMPLETED,
          ...(dogId ? { dogId } : {}),
        },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId,
          isDeleted: false,
          status: GoalStatus.ACTIVE,
          ...(dogId ? { dogId } : {}),
        },
      }),
    ]);

    const scopeType = dogId ? 'dog' : 'dashboard';
    const scopeId = dogId ?? null;
    const metrics = {
      session_count: sessionAgg._count.id,
      total_minutes: sessionAgg._sum.durationMinutes ?? 0,
      completed_goals: completedGoals,
      active_goals: activeGoals,
    };

    const existing = await this.prisma.statisticCache.findFirst({
      where: { ownerUserId, scopeType, scopeId },
    });

    if (existing) {
      await this.prisma.statisticCache.update({
        where: { id: existing.id },
        data: { metrics, calculatedAt: new Date() },
      });
    } else {
      await this.prisma.statisticCache.create({
        data: { ownerUserId, scopeType, scopeId, metrics },
      });
    }
  }

  /**
   * Permanent purge job for records whose soft-delete retention grace window has expired
   * (Backend Part 4 pp. 11-12 & Part 6 p. 11).
   */
  async runRetentionPurgeSweep() {
    const now = new Date();

    // 1. Purge soft-deleted media blobs past purgeScheduledAt
    const expiredMedia = await this.prisma.media.findMany({
      where: {
        isDeleted: true,
        purgeScheduledAt: { lte: now },
      },
      take: 100,
    });

    for (const m of expiredMedia) {
      await this.storage.deleteObject(m.cloudStorageKey);
      if (m.thumbnailStorageKey) {
        await this.storage.deleteObject(m.thumbnailStorageKey);
      }
      await this.prisma.media.delete({ where: { id: m.id } });
    }

    // 2. Purge expired data export files from private S3
    const expiredExports = await this.prisma.dataExportJob.findMany({
      where: {
        status: ExportJobStatus.READY,
        expiresAt: { lte: now },
      },
      take: 100,
    });

    for (const exp of expiredExports) {
      if (exp.outputStorageKey) {
        await this.storage.deleteObject(exp.outputStorageKey);
      }
      await this.prisma.dataExportJob.update({
        where: { id: exp.id },
        data: { status: ExportJobStatus.EXPIRED, outputStorageKey: null },
      });
    }

    // 3. Hard-purge soft-deleted accounts past their 30-day retention window
    const expiredAccounts = await this.prisma.account.findMany({
      where: {
        isDeleted: true,
        purgeScheduledAt: { lte: now },
      },
      take: 50,
    });

    for (const acc of expiredAccounts) {
      const accountMedia = await this.prisma.media.findMany({
        where: { ownerUserId: acc.id },
        select: { cloudStorageKey: true, thumbnailStorageKey: true },
      });
      for (const item of accountMedia) {
        await this.storage.deleteObject(item.cloudStorageKey);
        if (item.thumbnailStorageKey) {
          await this.storage.deleteObject(item.thumbnailStorageKey);
        }
      }

      await this.prisma.account.delete({ where: { id: acc.id } });
      await this.audit.record({
        action: 'ACCOUNT_HARD_PURGED',
        resourceType: 'account',
        resourceId: acc.id,
        metadata: { purged_at: now.toISOString() },
      });
    }

    return {
      purged_media: expiredMedia.length,
      expired_exports: expiredExports.length,
      purged_accounts: expiredAccounts.length,
    };
  }

  async onModuleDestroy() {
    await Promise.all(
      this.workers.map((w) => w.close().catch(() => undefined)),
    );
  }
}
