import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import {
  assertDogOwned,
  assertOptimisticVersion,
} from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import {
  CreateHealthRecordDto,
  CreateHealthReminderDto,
  ListHealthRecordsQueryDto,
  ListHealthRemindersQueryDto,
  UpdateHealthRecordDto,
  UpdateHealthReminderDto,
} from './dto/dog-health.dto';

@Injectable()
export class DogHealthService {
  constructor(private readonly prisma: PrismaService) {}

  async listRecords(
    user: AuthenticatedUser,
    query: ListHealthRecordsQueryDto,
  ) {
    const where: Prisma.HealthRecordWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.category ? { category: query.category } : {}),
      ...(query.area
        ? { area: { equals: query.area, mode: 'insensitive' } }
        : {}),
      ...(query.dateFrom || query.dateTo
        ? {
            recordedAt: {
              ...(query.dateFrom ? { gte: new Date(query.dateFrom) } : {}),
              ...(query.dateTo ? { lte: new Date(query.dateTo) } : {}),
            },
          }
        : {}),
      ...(query.search
        ? {
            OR: [
              { title: { contains: query.search, mode: 'insensitive' } },
              { area: { contains: query.search, mode: 'insensitive' } },
              { notes: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.healthRecord.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.healthRecord.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getRecord(user: AuthenticatedUser, id: string) {
    const record = await this.prisma.healthRecord.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!record) {
      throw new NotFoundException({
        error_code: 'HEALTH_RECORD_NOT_FOUND',
        message: 'Health record not found.',
      });
    }
    return record;
  }

  async createRecord(user: AuthenticatedUser, dto: CreateHealthRecordDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    const recordedAt = new Date(dto.recordedAt);

    const created = await this.prisma.healthRecord.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        category: dto.category,
        area: dto.area?.trim() ?? '',
        title: dto.title?.trim() || dto.area?.trim() || dto.category,
        recordedAt,
        recordedTimeLabel: dto.recordedTimeLabel ?? null,
        numericValue:
          dto.numericValue !== undefined
            ? new Prisma.Decimal(dto.numericValue)
            : null,
        unit: dto.unit?.trim() ?? null,
        fields: (dto.fields ?? {}) as Prisma.InputJsonValue,
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });

    await this.prisma.timelineEvent.upsert({
      where: {
        sourceType_sourceId: { sourceType: 'health', sourceId: created.id },
      },
      create: {
        ownerUserId: user.userId,
        dogId: created.dogId,
        sourceType: 'health',
        sourceId: created.id,
        category: 'Health',
        title: created.title || created.category,
        timelineDate: created.recordedAt,
        hasTime: Boolean(created.recordedTimeLabel),
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
      update: {
        title: created.title || created.category,
        timelineDate: created.recordedAt,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    return created;
  }

  async updateRecord(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateHealthRecordDto,
  ) {
    const existing = await this.getRecord(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const updated = await this.prisma.healthRecord.update({
      where: { id: existing.id },
      data: {
        area: dto.area?.trim(),
        title: dto.title?.trim(),
        recordedAt: dto.recordedAt ? new Date(dto.recordedAt) : undefined,
        recordedTimeLabel: dto.recordedTimeLabel,
        numericValue:
          dto.numericValue === undefined
            ? undefined
            : dto.numericValue === null
              ? null
              : new Prisma.Decimal(dto.numericValue),
        unit: dto.unit === undefined ? undefined : dto.unit?.trim() ?? null,
        fields: dto.fields ? (dto.fields as Prisma.InputJsonValue) : undefined,
        notes: dto.notes?.trim(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    await this.prisma.timelineEvent.updateMany({
      where: { sourceType: 'health', sourceId: updated.id },
      data: {
        title: updated.title || updated.category,
        timelineDate: updated.recordedAt,
        lastModifiedByDeviceId: user.deviceId,
      },
    });

    return updated;
  }

  async deleteRecord(user: AuthenticatedUser, id: string) {
    const existing = await this.getRecord(user, id);
    const now = new Date();
    const [updated] = await this.prisma.$transaction([
      this.prisma.healthRecord.update({
        where: { id: existing.id },
        data: {
          isDeleted: true,
          deletedAt: now,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      }),
      this.prisma.timelineEvent.updateMany({
        where: { sourceType: 'health', sourceId: existing.id },
        data: { isDeleted: true, deletedAt: now },
      }),
    ]);

    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  async listReminders(
    user: AuthenticatedUser,
    query: ListHealthRemindersQueryDto,
  ) {
    const now = new Date();
    let bucketFilter: Prisma.HealthReminderWhereInput = {};
    if (query.bucket === 'upcoming') {
      bucketFilter = { isCompleted: false, dueAt: { gte: now } };
    } else if (query.bucket === 'overdue') {
      bucketFilter = { isCompleted: false, dueAt: { lt: now } };
    } else if (query.bucket === 'completed') {
      bucketFilter = { isCompleted: true };
    }

    const where: Prisma.HealthReminderWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.category ? { category: query.category } : {}),
      ...bucketFilter,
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
      this.prisma.healthReminder.findMany({
        where,
        orderBy: { dueAt: query.bucket === 'upcoming' ? 'asc' : query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.healthReminder.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getReminder(user: AuthenticatedUser, id: string) {
    const reminder = await this.prisma.healthReminder.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!reminder) {
      throw new NotFoundException({
        error_code: 'HEALTH_REMINDER_NOT_FOUND',
        message: 'Health reminder not found.',
      });
    }
    return reminder;
  }

  async createReminder(user: AuthenticatedUser, dto: CreateHealthReminderDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    return this.prisma.healthReminder.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        title: dto.title.trim(),
        category: dto.category,
        dueAt: new Date(dto.dueAt),
        hasTime: dto.hasTime ?? false,
        repeatRule: dto.repeatRule?.trim() ?? 'None',
        linkedRecordId: dto.linkedRecordId ?? null,
        notifyOffset: dto.notifyOffset?.trim() ?? null,
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateReminder(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateHealthReminderDto,
  ) {
    const existing = await this.getReminder(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const completedAt =
      dto.isCompleted === true
        ? existing.completedAt ?? new Date()
        : dto.isCompleted === false
          ? null
          : undefined;

    return this.prisma.healthReminder.update({
      where: { id: existing.id },
      data: {
        title: dto.title?.trim(),
        category: dto.category,
        dueAt: dto.dueAt ? new Date(dto.dueAt) : undefined,
        hasTime: dto.hasTime,
        repeatRule: dto.repeatRule?.trim(),
        notifyOffset:
          dto.notifyOffset === undefined
            ? undefined
            : dto.notifyOffset?.trim() ?? null,
        notes: dto.notes?.trim(),
        isCompleted: dto.isCompleted,
        completedAt,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteReminder(user: AuthenticatedUser, id: string) {
    const existing = await this.getReminder(user, id);
    const updated = await this.prisma.healthReminder.update({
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
