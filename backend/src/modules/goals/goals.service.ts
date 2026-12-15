import { Injectable, NotFoundException } from '@nestjs/common';
import { GoalStatus, Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import {
  assertDogOwned,
  assertOptimisticVersion,
} from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import {
  CreateGoalDto,
  ListGoalsQueryDto,
  UpdateGoalDto,
} from './dto/goal.dto';

@Injectable()
export class GoalsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(user: AuthenticatedUser, query: ListGoalsQueryDto) {
    const where: Prisma.GoalWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.status ? { status: query.status } : {}),
      ...(query.category
        ? { category: { equals: query.category, mode: 'insensitive' } }
        : {}),
      ...(query.search
        ? {
            OR: [
              { title: { contains: query.search, mode: 'insensitive' } },
              { description: { contains: query.search, mode: 'insensitive' } },
              { notes: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.goal.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.goal.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getById(user: AuthenticatedUser, id: string) {
    const goal = await this.prisma.goal.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!goal) {
      throw new NotFoundException({
        error_code: 'GOAL_NOT_FOUND',
        message: 'Goal not found.',
      });
    }
    return goal;
  }

  async create(user: AuthenticatedUser, dto: CreateGoalDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);

    return this.prisma.goal.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        skillExerciseId: dto.skillExerciseId ?? null,
        scActivityId: dto.scActivityId ?? null,
        title: dto.title.trim(),
        category: dto.category.trim(),
        trackingMode: dto.trackingMode,
        targetUnit: dto.targetUnit?.trim() ?? null,
        targetValue:
          dto.targetValue !== undefined
            ? new Prisma.Decimal(dto.targetValue)
            : null,
        currentValue: new Prisma.Decimal(dto.currentValue ?? 0),
        priority: dto.priority ?? null,
        dueDate: dto.dueDate ? new Date(dto.dueDate) : null,
        description: dto.description?.trim() ?? null,
        notes: dto.notes?.trim() ?? null,
        linkedRecordIds: (dto.linkedRecordIds ?? []) as Prisma.InputJsonValue,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async update(user: AuthenticatedUser, id: string, dto: UpdateGoalDto) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const completedAt =
      dto.status === GoalStatus.COMPLETED
        ? existing.completedAt ?? new Date()
        : dto.status
          ? null
          : undefined;

    const updated = await this.prisma.goal.update({
      where: { id: existing.id },
      data: {
        title: dto.title?.trim(),
        category: dto.category?.trim(),
        trackingMode: dto.trackingMode,
        targetUnit:
          dto.targetUnit === undefined
            ? undefined
            : dto.targetUnit?.trim() ?? null,
        targetValue:
          dto.targetValue === undefined
            ? undefined
            : dto.targetValue === null
              ? null
              : new Prisma.Decimal(dto.targetValue),
        currentValue:
          dto.currentValue !== undefined
            ? new Prisma.Decimal(dto.currentValue)
            : undefined,
        status: dto.status,
        completedAt,
        priority: dto.priority,
        dueDate:
          dto.dueDate === undefined
            ? undefined
            : dto.dueDate === null
              ? null
              : new Date(dto.dueDate),
        description:
          dto.description === undefined
            ? undefined
            : dto.description?.trim() ?? null,
        notes:
          dto.notes === undefined ? undefined : dto.notes?.trim() ?? null,
        linkedRecordIds: dto.linkedRecordIds
          ? (dto.linkedRecordIds as Prisma.InputJsonValue)
          : undefined,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    if (updated.status === GoalStatus.COMPLETED && updated.completedAt) {
      await this.prisma.timelineEvent.upsert({
        where: {
          sourceType_sourceId: { sourceType: 'goal', sourceId: updated.id },
        },
        create: {
          ownerUserId: user.userId,
          dogId: updated.dogId,
          sourceType: 'goal',
          sourceId: updated.id,
          category: 'Goals',
          title: updated.title,
          timelineDate: updated.completedAt,
          hasTime: false,
          createdByDeviceId: user.deviceId,
          lastModifiedByDeviceId: user.deviceId,
        },
        update: {
          title: updated.title,
          timelineDate: updated.completedAt,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      });
    }

    return updated;
  }

  async toggleArchive(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.goal.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async softDelete(user: AuthenticatedUser, id: string) {
    const existing = await this.getById(user, id);
    const updated = await this.prisma.goal.update({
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
