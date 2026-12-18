import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import {
  assertDogOwned,
  assertOptimisticVersion,
} from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import {
  CreateHomeworkDto,
  CreateTrainerClientDto,
  CreateTrainerNoteDto,
  LinkClientDogAccessDto,
  ListTrainerQueryDto,
  UpdateHomeworkDto,
  UpdateTrainerClientDto,
  UpsertTrainerProfileDto,
} from './dto/trainer.dto';

@Injectable()
export class TrainerService {
  constructor(private readonly prisma: PrismaService) {}

  // ── Trainer Business Profile ─────────────────────────────────────────────

  async getProfile(user: AuthenticatedUser) {
    const profile = await this.prisma.trainerProfile.findUnique({
      where: { ownerUserId: user.userId },
    });
    return profile ?? { ownerUserId: user.userId, businessName: '', trainerName: '', bio: '' };
  }

  async upsertProfile(user: AuthenticatedUser, dto: UpsertTrainerProfileDto) {
    return this.prisma.trainerProfile.upsert({
      where: { ownerUserId: user.userId },
      create: {
        ownerUserId: user.userId,
        businessName: dto.businessName?.trim() ?? '',
        trainerName: dto.trainerName?.trim() ?? '',
        bio: dto.bio?.trim() ?? '',
        contactEmail: dto.contactEmail?.trim() ?? '',
        instagram: dto.instagram?.trim() ?? '',
        website: dto.website?.trim() ?? '',
        avatarMediaId: dto.avatarMediaId ?? null,
        coverMediaId: dto.coverMediaId ?? null,
        expertise: (dto.expertise ?? []) as Prisma.InputJsonValue,
        qualifications: (dto.qualifications ?? []) as Prisma.InputJsonValue,
        services: (dto.services ?? []) as Prisma.InputJsonValue,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
      update: {
        businessName: dto.businessName?.trim(),
        trainerName: dto.trainerName?.trim(),
        bio: dto.bio?.trim(),
        contactEmail: dto.contactEmail?.trim(),
        instagram: dto.instagram?.trim(),
        website: dto.website?.trim(),
        avatarMediaId: dto.avatarMediaId,
        coverMediaId: dto.coverMediaId,
        expertise: dto.expertise
          ? (dto.expertise as Prisma.InputJsonValue)
          : undefined,
        qualifications: dto.qualifications
          ? (dto.qualifications as Prisma.InputJsonValue)
          : undefined,
        services: dto.services
          ? (dto.services as Prisma.InputJsonValue)
          : undefined,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  // ── Clients & Client-Dog Access Grants (never duplicate Dog rows) ────────

  async listClients(user: AuthenticatedUser, query: ListTrainerQueryDto) {
    const where: Prisma.TrainerClientWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { email: { contains: query.search, mode: 'insensitive' } },
              { phone: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.trainerClient.findMany({
        where,
        include: {
          dogAccesses: {
            where: { isDeleted: false },
            include: { dog: { select: { id: true, name: true, breed: true } } },
          },
        },
        orderBy: [{ isPinned: 'desc' }, { updatedAt: query.sortOrder }],
        skip,
        take: query.limit,
      }),
      this.prisma.trainerClient.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createClient(user: AuthenticatedUser, dto: CreateTrainerClientDto) {
    return this.prisma.trainerClient.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        linkedClientAccountId: dto.linkedClientAccountId ?? null,
        name: dto.name.trim(),
        email: dto.email?.trim() ?? '',
        phone: dto.phone?.trim() ?? '',
        clientSince: dto.clientSince ? new Date(dto.clientSince) : new Date(),
        isActive: dto.isActive ?? true,
        isPinned: dto.isPinned ?? false,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateClient(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateTrainerClientDto,
  ) {
    const existing = await this.findOwnedClient(user.userId, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.trainerClient.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        email: dto.email?.trim(),
        phone: dto.phone?.trim(),
        isActive: dto.isActive,
        isPinned: dto.isPinned,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async archiveClient(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.findOwnedClient(user.userId, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.trainerClient.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteClient(user: AuthenticatedUser, id: string) {
    const existing = await this.findOwnedClient(user.userId, id);
    const updated = await this.prisma.trainerClient.update({
      where: { id: existing.id },
      data: {
        isDeleted: true,
        deletedAt: new Date(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  async upsertClientDogAccess(
    user: AuthenticatedUser,
    clientId: string,
    dto: LinkClientDogAccessDto,
  ) {
    await this.findOwnedClient(user.userId, clientId);
    await assertDogOwned(this.prisma, dto.dogId, user.userId);

    const existing = await this.prisma.clientDogAccess.findUnique({
      where: {
        trainerClientId_dogId: { trainerClientId: clientId, dogId: dto.dogId },
      },
    });

    const historyEntry = {
      actor: user.email,
      summary: `Set preset "${dto.preset}" (${(dto.grants ?? []).length} grants)`,
      at: new Date().toISOString(),
    };
    const prevHistory = Array.isArray(existing?.changeHistory)
      ? (existing.changeHistory as Record<string, unknown>[])
      : [];

    return this.prisma.clientDogAccess.upsert({
      where: {
        trainerClientId_dogId: { trainerClientId: clientId, dogId: dto.dogId },
      },
      create: {
        ownerUserId: user.userId,
        trainerClientId: clientId,
        dogId: dto.dogId,
        preset: dto.preset,
        grants: (dto.grants ?? []) as Prisma.InputJsonValue,
        changeHistory: [historyEntry] as Prisma.InputJsonValue,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
      update: {
        preset: dto.preset,
        grants: (dto.grants ?? []) as Prisma.InputJsonValue,
        changeHistory: [...prevHistory, historyEntry] as Prisma.InputJsonValue,
        isDeleted: false,
        deletedAt: null,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  // ── Homework ─────────────────────────────────────────────────────────────

  async listHomeworks(user: AuthenticatedUser, query: ListTrainerQueryDto) {
    const where: Prisma.HomeworkWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.trainerClientId
        ? { trainerClientId: query.trainerClientId }
        : {}),
      ...(query.search
        ? { title: { contains: query.search, mode: 'insensitive' } }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.homework.findMany({
        where,
        orderBy: { createdAt: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.homework.count({ where }),
    ]);
    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createHomework(user: AuthenticatedUser, dto: CreateHomeworkDto) {
    await this.findOwnedClient(user.userId, dto.trainerClientId);
    return this.prisma.homework.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        trainerClientId: dto.trainerClientId,
        dogId: dto.dogId ?? null,
        title: dto.title.trim(),
        instructions: dto.instructions?.trim() ?? '',
        dueDate: dto.dueDate ? new Date(dto.dueDate) : null,
        progress: dto.progress,
        isAssigned: dto.isAssigned ?? true,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateHomework(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateHomeworkDto,
  ) {
    const existing = await this.prisma.homework.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'HOMEWORK_NOT_FOUND',
        message: 'Homework record not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.homework.update({
      where: { id: existing.id },
      data: {
        title: dto.title?.trim(),
        instructions: dto.instructions?.trim(),
        dueDate:
          dto.dueDate === undefined
            ? undefined
            : dto.dueDate === null
              ? null
              : new Date(dto.dueDate),
        progress: dto.progress,
        isAssigned: dto.isAssigned,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteHomework(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.homework.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'HOMEWORK_NOT_FOUND',
        message: 'Homework record not found.',
      });
    }
    const updated = await this.prisma.homework.update({
      where: { id: existing.id },
      data: {
        isDeleted: true,
        deletedAt: new Date(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  // ── Private Trainer Notes (never shared with clients) ────────────────────

  async listNotes(user: AuthenticatedUser, query: ListTrainerQueryDto) {
    const where: Prisma.TrainerNoteWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      ...(query.trainerClientId
        ? { trainerClientId: query.trainerClientId }
        : {}),
    };
    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.trainerNote.findMany({
        where,
        orderBy: { recordedAt: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.trainerNote.count({ where }),
    ]);
    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createNote(user: AuthenticatedUser, dto: CreateTrainerNoteDto) {
    await this.findOwnedClient(user.userId, dto.trainerClientId);
    return this.prisma.trainerNote.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        trainerClientId: dto.trainerClientId,
        body: dto.body.trim(),
        recordedAt: dto.recordedAt ? new Date(dto.recordedAt) : new Date(),
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async deleteNote(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.trainerNote.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'TRAINER_NOTE_NOT_FOUND',
        message: 'Trainer note not found.',
      });
    }
    const updated = await this.prisma.trainerNote.update({
      where: { id: existing.id },
      data: {
        isDeleted: true,
        deletedAt: new Date(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  private async findOwnedClient(ownerUserId: string, id: string) {
    const client = await this.prisma.trainerClient.findFirst({
      where: { id, ownerUserId, isDeleted: false },
    });
    if (!client) {
      throw new NotFoundException({
        error_code: 'TRAINER_CLIENT_NOT_FOUND',
        message: 'Trainer client not found.',
      });
    }
    return client;
  }

  async getReports(user: AuthenticatedUser) {
    const now = new Date();
    const weekLater = new Date(now.getTime() + 7 * 24 * 60 * 60_000);

    const [
      activeClients,
      archivedClients,
      pinnedClients,
      linkedDogsCount,
      homeworks,
      privateNotesCount,
    ] = await Promise.all([
      this.prisma.trainerClient.count({
        where: { ownerUserId: user.userId, isDeleted: false, isArchived: false },
      }),
      this.prisma.trainerClient.count({
        where: { ownerUserId: user.userId, isDeleted: false, isArchived: true },
      }),
      this.prisma.trainerClient.count({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          isPinned: true,
        },
      }),
      this.prisma.clientDogAccess.count({
        where: { ownerUserId: user.userId, isDeleted: false },
      }),
      this.prisma.homework.findMany({
        where: { ownerUserId: user.userId, isDeleted: false, isArchived: false },
        select: { id: true, title: true, progress: true, dueDate: true, trainerClientId: true },
      }),
      this.prisma.trainerNote.count({
        where: { ownerUserId: user.userId, isDeleted: false },
      }),
    ]);

    const byProgress: Record<string, number> = {};
    let overdueCount = 0;
    const upcomingDue: Array<{
      id: string;
      title: string;
      due_date: string;
      progress: string;
      trainer_client_id: string;
    }> = [];

    for (const hw of homeworks) {
      const key = hw.progress || 'Not started';
      byProgress[key] = (byProgress[key] ?? 0) + 1;

      const isDone = key.toLowerCase() === 'completed';
      if (hw.dueDate && !isDone) {
        if (hw.dueDate < now) {
          overdueCount += 1;
        } else if (hw.dueDate <= weekLater) {
          upcomingDue.push({
            id: hw.id,
            title: hw.title,
            due_date: hw.dueDate.toISOString(),
            progress: hw.progress,
            trainer_client_id: hw.trainerClientId,
          });
        }
      }
    }

    return {
      generated_at: now.toISOString(),
      clients: {
        active: activeClients,
        archived: archivedClients,
        pinned: pinnedClients,
      },
      linked_dogs_count: linkedDogsCount,
      private_notes_count: privateNotesCount,
      homeworks: {
        total_active: homeworks.length,
        overdue: overdueCount,
        by_progress: byProgress,
        upcoming_due_7d: upcomingDue.slice(0, 20),
      },
    };
  }

  async listSharedDogsForClient(user: AuthenticatedUser) {
    const accesses = await this.prisma.clientDogAccess.findMany({
      where: {
        isDeleted: false,
        trainerClient: {
          isDeleted: false,
          OR: [
            { linkedClientAccountId: user.userId },
            ...(user.email
              ? [{ email: { equals: user.email, mode: 'insensitive' as const } }]
              : []),
          ],
        },
      },
      include: {
        dog: true,
        trainerClient: { select: { id: true, name: true, ownerUserId: true } },
      },
    });

    return accesses
      .filter((a) => !a.dog.isDeleted)
      .map((a) => ({
        access_id: a.id,
        preset: a.preset,
        grants: a.grants,
        trainer_user_id: a.ownerUserId,
        client_id: a.trainerClientId,
        dog: {
          id: a.dog.id,
          name: a.dog.name,
          breed: a.dog.breed,
          sex: a.dog.sex,
          age_label: a.dog.ageLabel,
          health_summary: a.dog.healthSummary,
          hero_media_id: a.dog.heroMediaId,
        },
      }));
  }

  async getSharedDogForClient(user: AuthenticatedUser, dogId: string) {
    const access = await this.prisma.clientDogAccess.findFirst({
      where: {
        dogId,
        isDeleted: false,
        trainerClient: {
          isDeleted: false,
          OR: [
            { linkedClientAccountId: user.userId },
            ...(user.email
              ? [{ email: { equals: user.email, mode: 'insensitive' as const } }]
              : []),
          ],
        },
      },
      include: { dog: true },
    });

    if (!access || access.dog.isDeleted) {
      throw new NotFoundException({
        error_code: 'SHARED_DOG_NOT_FOUND',
        message: 'Shared dog record not found or access has been revoked.',
      });
    }

    const grants = Array.isArray(access.grants)
      ? (access.grants as string[]).map((g) => String(g).toLowerCase())
      : [];
    const allowAll =
      grants.length === 0 ||
      grants.includes('all') ||
      grants.includes('read_all');

    const [sessions, goals, homeworks] = await Promise.all([
      allowAll || grants.includes('sessions') || grants.includes('training')
        ? this.prisma.session.findMany({
            where: {
              dogId,
              ownerUserId: access.ownerUserId,
              isDeleted: false,
              isDraft: false,
            },
            orderBy: { sessionDate: 'desc' },
            take: 25,
          })
        : Promise.resolve([]),
      allowAll || grants.includes('goals')
        ? this.prisma.goal.findMany({
            where: { dogId, ownerUserId: access.ownerUserId, isDeleted: false },
            take: 25,
          })
        : Promise.resolve([]),
      this.prisma.homework.findMany({
        where: {
          trainerClientId: access.trainerClientId,
          ownerUserId: access.ownerUserId,
          isDeleted: false,
          OR: [{ dogId }, { dogId: null }],
        },
        orderBy: { createdAt: 'desc' },
        take: 25,
      }),
    ]);

    return {
      preset: access.preset,
      grants: access.grants,
      dog: access.dog,
      sessions,
      goals,
      homeworks,
    };
  }

  async listSharedHomeworksForClient(user: AuthenticatedUser) {
    return this.prisma.homework.findMany({
      where: {
        isDeleted: false,
        trainerClient: {
          isDeleted: false,
          OR: [
            { linkedClientAccountId: user.userId },
            ...(user.email
              ? [{ email: { equals: user.email, mode: 'insensitive' as const } }]
              : []),
          ],
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
  }
}
