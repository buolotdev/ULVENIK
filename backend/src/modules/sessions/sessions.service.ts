import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma, SessionType } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import {
  assertDogOwned,
  assertOptimisticVersion,
} from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import {
  CreateSessionDto,
  ListSessionsQueryDto,
  UpdateSessionDto,
} from './dto/session.dto';

const SESSION_INCLUDE = {
  equipment: { include: { equipment: true } },
  rewards: { include: { reward: true } },
  skills: { include: { skillExercise: true } },
  activities: { include: { activity: true } },
  tags: true,
} satisfies Prisma.SessionInclude;

@Injectable()
export class SessionsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(user: AuthenticatedUser, query: ListSessionsQueryDto) {
    const where: Prisma.SessionWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.sessionType ? { sessionType: query.sessionType } : {}),
      ...(query.sportId ? { sportId: query.sportId } : {}),
      ...(query.isDraft !== undefined ? { isDraft: query.isDraft } : {}),
      ...(query.dateFrom || query.dateTo
        ? {
            sessionDate: {
              ...(query.dateFrom ? { gte: new Date(query.dateFrom) } : {}),
              ...(query.dateTo ? { lte: new Date(query.dateTo) } : {}),
            },
          }
        : {}),
      ...(query.skillId
        ? { skills: { some: { skillExerciseId: query.skillId } } }
        : {}),
      ...(query.activityId
        ? { activities: { some: { activityId: query.activityId } } }
        : {}),
      ...(query.equipmentId
        ? { equipment: { some: { equipmentId: query.equipmentId } } }
        : {}),
      ...(query.tag
        ? { tags: { some: { tag: query.tag.trim().toLowerCase() } } }
        : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { notes: { contains: query.search, mode: 'insensitive' } },
              { location: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.session.findMany({
        where,
        include: SESSION_INCLUDE,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.session.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getById(user: AuthenticatedUser, id: string) {
    const session = await this.prisma.session.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
      include: SESSION_INCLUDE,
    });
    if (!session) {
      throw new NotFoundException({
        error_code: 'SESSION_NOT_FOUND',
        message: 'Session record not found.',
      });
    }
    return session;
  }

  async create(user: AuthenticatedUser, dto: CreateSessionDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    const sessionDate = new Date(dto.sessionDate);
    const uniqueTags = Array.from(
      new Set((dto.tags ?? []).map((t) => t.trim().toLowerCase()).filter(Boolean)),
    );

    const created = await this.prisma.session.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        sportId: dto.sportId ?? null,
        sessionType: dto.sessionType,
        name: dto.name.trim(),
        sessionDate,
        durationMinutes: dto.durationMinutes ?? null,
        rating: dto.rating
          ? (dto.rating as Prisma.InputJsonValue)
          : Prisma.JsonNull,
        weather: dto.weather?.trim() ?? null,
        location: dto.location?.trim() ?? null,
        notes: dto.notes?.trim() ?? '',
        structuredEntries: (dto.structuredEntries ?? []) as Prisma.InputJsonValue,
        isDraft: dto.isDraft ?? false,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
        equipment: dto.equipmentIds?.length
          ? {
              create: Array.from(new Set(dto.equipmentIds)).map(
                (equipmentId) => ({ equipmentId }),
              ),
            }
          : undefined,
        rewards: dto.rewardIds?.length
          ? {
              create: Array.from(new Set(dto.rewardIds)).map((rewardId) => ({
                rewardId,
              })),
            }
          : undefined,
        skills: dto.skillIds?.length
          ? {
              create: Array.from(new Set(dto.skillIds)).map(
                (skillExerciseId) => ({ skillExerciseId }),
              ),
            }
          : undefined,
        activities: dto.activities?.length
          ? {
              create: dto.activities.map((a) => ({
                activityId: a.activityId,
                values: (a.values ?? {}) as Prisma.InputJsonValue,
              })),
            }
          : undefined,
        tags: uniqueTags.length
          ? { create: uniqueTags.map((tag) => ({ tag })) }
          : undefined,
      },
      include: SESSION_INCLUDE,
    });

    await this.projectToTimelineAndDog(user, created);
    return created;
  }

  async update(user: AuthenticatedUser, id: string, dto: UpdateSessionDto) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const uniqueTags =
      dto.tags !== undefined
        ? Array.from(
            new Set(dto.tags.map((t) => t.trim().toLowerCase()).filter(Boolean)),
          )
        : undefined;

    const updated = await this.prisma.session.update({
      where: { id: existing.id },
      data: {
        sportId: dto.sportId,
        name: dto.name?.trim(),
        sessionDate: dto.sessionDate ? new Date(dto.sessionDate) : undefined,
        durationMinutes: dto.durationMinutes,
        rating:
          dto.rating === undefined
            ? undefined
            : dto.rating === null
              ? Prisma.JsonNull
              : (dto.rating as Prisma.InputJsonValue),
        weather:
          dto.weather === undefined ? undefined : dto.weather?.trim() ?? null,
        location:
          dto.location === undefined ? undefined : dto.location?.trim() ?? null,
        notes: dto.notes?.trim(),
        structuredEntries: dto.structuredEntries
          ? (dto.structuredEntries as Prisma.InputJsonValue)
          : undefined,
        isDraft: dto.isDraft,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
        equipment:
          dto.equipmentIds !== undefined
            ? {
                deleteMany: {},
                create: Array.from(new Set(dto.equipmentIds)).map(
                  (equipmentId) => ({ equipmentId }),
                ),
              }
            : undefined,
        rewards:
          dto.rewardIds !== undefined
            ? {
                deleteMany: {},
                create: Array.from(new Set(dto.rewardIds)).map((rewardId) => ({
                  rewardId,
                })),
              }
            : undefined,
        skills:
          dto.skillIds !== undefined
            ? {
                deleteMany: {},
                create: Array.from(new Set(dto.skillIds)).map(
                  (skillExerciseId) => ({ skillExerciseId }),
                ),
              }
            : undefined,
        activities:
          dto.activities !== undefined
            ? {
                deleteMany: {},
                create: dto.activities.map((a) => ({
                  activityId: a.activityId,
                  values: (a.values ?? {}) as Prisma.InputJsonValue,
                })),
              }
            : undefined,
        tags:
          uniqueTags !== undefined
            ? {
                deleteMany: {},
                create: uniqueTags.map((tag) => ({ tag })),
              }
            : undefined,
      },
      include: SESSION_INCLUDE,
    });

    await this.projectToTimelineAndDog(user, updated);
    return updated;
  }

  async toggleArchive(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.session.update({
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
    const now = new Date();

    const [updated] = await this.prisma.$transaction([
      this.prisma.session.update({
        where: { id: existing.id },
        data: {
          isDeleted: true,
          deletedAt: now,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      }),
      this.prisma.timelineEvent.updateMany({
        where: { sourceType: 'session', sourceId: existing.id },
        data: { isDeleted: true, deletedAt: now },
      }),
    ]);

    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  private async projectToTimelineAndDog(
    user: AuthenticatedUser,
    session: {
      id: string;
      dogId: string;
      sessionType: SessionType;
      name: string;
      sessionDate: Date;
      durationMinutes: number | null;
      isDraft: boolean;
    },
  ) {
    if (session.isDraft) return;

    const category =
      session.sessionType === SessionType.SC
        ? 'S&C'
        : session.sessionType === SessionType.SPORT
          ? 'Sport'
          : 'Training';

    await Promise.all([
      this.prisma.timelineEvent.upsert({
        where: {
          sourceType_sourceId: { sourceType: 'session', sourceId: session.id },
        },
        create: {
          ownerUserId: user.userId,
          dogId: session.dogId,
          sourceType: 'session',
          sourceId: session.id,
          category,
          title: session.name,
          timelineDate: session.sessionDate,
          hasTime: true,
          durationMinutes: session.durationMinutes,
          createdByDeviceId: user.deviceId,
          lastModifiedByDeviceId: user.deviceId,
        },
        update: {
          category,
          title: session.name,
          timelineDate: session.sessionDate,
          durationMinutes: session.durationMinutes,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      }),
      this.prisma.dog.update({
        where: { id: session.dogId },
        data: { lastActiveAt: session.sessionDate },
      }),
    ]);
  }
}
