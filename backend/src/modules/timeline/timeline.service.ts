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
  CreateMilestoneDto,
  CreateSmartCollectionDto,
  ListSmartCollectionsQueryDto,
  ListTimelineQueryDto,
  ToggleTimelineFavouriteDto,
  UpdateMilestoneDto,
  UpdateSmartCollectionDto,
} from './dto/timeline.dto';

@Injectable()
export class TimelineService {
  constructor(private readonly prisma: PrismaService) {}

  async listEvents(user: AuthenticatedUser, query: ListTimelineQueryDto) {
    const where: Prisma.TimelineEventWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.category
        ? { category: { equals: query.category, mode: 'insensitive' } }
        : {}),
      ...(query.isFavourite !== undefined
        ? { isFavourite: query.isFavourite }
        : {}),
      ...(query.dateFrom || query.dateTo
        ? {
            timelineDate: {
              ...(query.dateFrom ? { gte: new Date(query.dateFrom) } : {}),
              ...(query.dateTo ? { lte: new Date(query.dateTo) } : {}),
            },
          }
        : {}),
      ...(query.search
        ? { title: { contains: query.search, mode: 'insensitive' } }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.timelineEvent.findMany({
        where,
        orderBy: { timelineDate: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.timelineEvent.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async toggleEventFavourite(
    user: AuthenticatedUser,
    id: string,
    dto: ToggleTimelineFavouriteDto,
  ) {
    const existing = await this.prisma.timelineEvent.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'TIMELINE_EVENT_NOT_FOUND',
        message: 'Timeline event not found.',
      });
    }

    return this.prisma.timelineEvent.update({
      where: { id: existing.id },
      data: {
        isFavourite: dto.isFavourite,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async toggleEventArchive(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.prisma.timelineEvent.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'TIMELINE_EVENT_NOT_FOUND',
        message: 'Timeline event not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.timelineEvent.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  // ── Milestones ───────────────────────────────────────────────────────────

  async listMilestones(user: AuthenticatedUser, query: ListTimelineQueryDto) {
    const where: Prisma.MilestoneWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.search
        ? {
            OR: [
              { title: { contains: query.search, mode: 'insensitive' } },
              { notes: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.milestone.findMany({
        where,
        orderBy: { milestoneDate: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.milestone.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createMilestone(user: AuthenticatedUser, dto: CreateMilestoneDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    const date = new Date(dto.milestoneDate);

    const created = await this.prisma.milestone.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        title: dto.title.trim(),
        milestoneDate: date,
        timeLabel: dto.timeLabel ?? null,
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });

    await this.prisma.timelineEvent.upsert({
      where: {
        sourceType_sourceId: { sourceType: 'milestone', sourceId: created.id },
      },
      create: {
        ownerUserId: user.userId,
        dogId: created.dogId,
        sourceType: 'milestone',
        sourceId: created.id,
        category: 'Milestones',
        title: created.title,
        timelineDate: created.milestoneDate,
        hasTime: Boolean(created.timeLabel),
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
      update: {
        title: created.title,
        timelineDate: created.milestoneDate,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    return created;
  }

  async updateMilestone(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateMilestoneDto,
  ) {
    const existing = await this.prisma.milestone.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'MILESTONE_NOT_FOUND',
        message: 'Milestone not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const updated = await this.prisma.milestone.update({
      where: { id: existing.id },
      data: {
        title: dto.title?.trim(),
        milestoneDate: dto.milestoneDate
          ? new Date(dto.milestoneDate)
          : undefined,
        timeLabel: dto.timeLabel,
        notes: dto.notes?.trim(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    await this.prisma.timelineEvent.updateMany({
      where: { sourceType: 'milestone', sourceId: updated.id },
      data: {
        title: updated.title,
        timelineDate: updated.milestoneDate,
        lastModifiedByDeviceId: user.deviceId,
      },
    });

    return updated;
  }

  async deleteMilestone(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.milestone.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'MILESTONE_NOT_FOUND',
        message: 'Milestone not found.',
      });
    }
    const now = new Date();
    const [updated] = await this.prisma.$transaction([
      this.prisma.milestone.update({
        where: { id: existing.id },
        data: {
          isDeleted: true,
          deletedAt: now,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      }),
      this.prisma.timelineEvent.updateMany({
        where: { sourceType: 'milestone', sourceId: existing.id },
        data: { isDeleted: true, deletedAt: now },
      }),
    ]);

    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  // ── Smart Collections ────────────────────────────────────────────────────

  async listSmartCollections(
    user: AuthenticatedUser,
    query: ListSmartCollectionsQueryDto,
  ) {
    const where: Prisma.SmartCollectionWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.search
        ? { name: { contains: query.search, mode: 'insensitive' } }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.smartCollection.findMany({
        where,
        orderBy: [{ isPinned: 'desc' }, { updatedAt: query.sortOrder }],
        skip,
        take: query.limit,
      }),
      this.prisma.smartCollection.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createSmartCollection(
    user: AuthenticatedUser,
    dto: CreateSmartCollectionDto,
  ) {
    return this.prisma.smartCollection.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        name: dto.name.trim(),
        categoryFilter: dto.categoryFilter ?? 'All Record Types',
        mediaOnly: dto.mediaOnly ?? false,
        minMinutes: dto.minMinutes ?? null,
        isPinned: dto.isPinned ?? false,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateSmartCollection(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateSmartCollectionDto,
  ) {
    const existing = await this.prisma.smartCollection.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'SMART_COLLECTION_NOT_FOUND',
        message: 'Smart collection not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.smartCollection.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        categoryFilter: dto.categoryFilter,
        mediaOnly: dto.mediaOnly,
        minMinutes: dto.minMinutes,
        isPinned: dto.isPinned,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteSmartCollection(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.smartCollection.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'SMART_COLLECTION_NOT_FOUND',
        message: 'Smart collection not found.',
      });
    }
    const updated = await this.prisma.smartCollection.update({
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
}
