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
  CreateScActivityDto,
  CreateSkillExerciseDto,
  ListScActivitiesQueryDto,
  ListSkillsQueryDto,
  UpdateScActivityDto,
  UpdateSkillExerciseDto,
} from './dto/training.dto';

@Injectable()
export class TrainingService {
  constructor(private readonly prisma: PrismaService) {}

  // ── Skills & Exercises ───────────────────────────────────────────────────

  async listSkills(user: AuthenticatedUser, query: ListSkillsQueryDto) {
    const where: Prisma.SkillExerciseWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.kind ? { kind: query.kind } : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { description: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.skillExercise.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.skillExercise.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getSkill(user: AuthenticatedUser, id: string) {
    const skill = await this.prisma.skillExercise.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!skill) {
      throw new NotFoundException({
        error_code: 'SKILL_NOT_FOUND',
        message: 'Skill or exercise not found.',
      });
    }
    return skill;
  }

  async createSkill(user: AuthenticatedUser, dto: CreateSkillExerciseDto) {
    if (dto.dogId) {
      await assertDogOwned(this.prisma, dto.dogId, user.userId);
    }

    return this.prisma.skillExercise.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId ?? null,
        kind: dto.kind,
        name: dto.name.trim(),
        description: dto.description?.trim() ?? '',
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateSkill(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateSkillExerciseDto,
  ) {
    const existing = await this.getSkill(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.skillExercise.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        description: dto.description?.trim(),
        notes: dto.notes?.trim(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async archiveSkill(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.getSkill(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.skillExercise.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteSkill(user: AuthenticatedUser, id: string) {
    const existing = await this.getSkill(user, id);
    const updated = await this.prisma.skillExercise.update({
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

  // ── Strength & Conditioning Activities ───────────────────────────────────

  async listScActivities(
    user: AuthenticatedUser,
    query: ListScActivitiesQueryDto,
  ) {
    const where: Prisma.ScActivityWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { description: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.scActivity.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.scActivity.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getScActivity(user: AuthenticatedUser, id: string) {
    const activity = await this.prisma.scActivity.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!activity) {
      throw new NotFoundException({
        error_code: 'SC_ACTIVITY_NOT_FOUND',
        message: 'Strength & Conditioning activity not found.',
      });
    }
    return activity;
  }

  async createScActivity(user: AuthenticatedUser, dto: CreateScActivityDto) {
    if (dto.dogId) {
      await assertDogOwned(this.prisma, dto.dogId, user.userId);
    }

    return this.prisma.scActivity.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId ?? null,
        name: dto.name.trim(),
        description: dto.description?.trim() ?? '',
        measures: (dto.measures ?? []) as Prisma.InputJsonValue,
        measureUnits: (dto.measureUnits ?? {}) as Prisma.InputJsonValue,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateScActivity(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateScActivityDto,
  ) {
    const existing = await this.getScActivity(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.scActivity.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        description: dto.description?.trim(),
        measures: dto.measures
          ? (dto.measures as Prisma.InputJsonValue)
          : undefined,
        measureUnits: dto.measureUnits
          ? (dto.measureUnits as Prisma.InputJsonValue)
          : undefined,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async archiveScActivity(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.getScActivity(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.scActivity.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteScActivity(user: AuthenticatedUser, id: string) {
    const existing = await this.getScActivity(user, id);
    const updated = await this.prisma.scActivity.update({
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
