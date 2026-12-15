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
  CreateCompetitionAwardDto,
  CreateCompetitionDto,
  CreateSportDto,
  ListSportsQueryDto,
  UpdateCompetitionDto,
  UpdateSportDto,
} from './dto/sport.dto';

@Injectable()
export class SportsService {
  constructor(private readonly prisma: PrismaService) {}

  async listSports(user: AuthenticatedUser, query: ListSportsQueryDto) {
    const where: Prisma.SportWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId
        ? { dogSports: { some: { dogId: query.dogId } } }
        : {}),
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
      this.prisma.sport.findMany({
        where,
        orderBy: { name: 'asc' },
        skip,
        take: query.limit,
      }),
      this.prisma.sport.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createSport(user: AuthenticatedUser, dto: CreateSportDto) {
    return this.prisma.sport.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        name: dto.name.trim(),
        description: dto.description?.trim() ?? '',
        notes: dto.notes?.trim() ?? '',
        settings: (dto.settings ?? {}) as Prisma.InputJsonValue,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateSport(user: AuthenticatedUser, id: string, dto: UpdateSportDto) {
    const existing = await this.findOwnedSport(user.userId, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.sport.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        description: dto.description?.trim(),
        notes: dto.notes?.trim(),
        settings: dto.settings
          ? (dto.settings as Prisma.InputJsonValue)
          : undefined,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async archiveSport(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.findOwnedSport(user.userId, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.sport.update({
      where: { id: existing.id },
      data: {
        isArchived: dto.isArchived,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteSport(user: AuthenticatedUser, id: string) {
    const existing = await this.findOwnedSport(user.userId, id);
    const updated = await this.prisma.sport.update({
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

  async linkDog(user: AuthenticatedUser, sportId: string, dogId: string) {
    await this.findOwnedSport(user.userId, sportId);
    await assertDogOwned(this.prisma, dogId, user.userId);
    return this.prisma.dogSport.upsert({
      where: { dogId_sportId: { dogId, sportId } },
      create: { dogId, sportId },
      update: {},
    });
  }

  async unlinkDog(user: AuthenticatedUser, sportId: string, dogId: string) {
    await this.findOwnedSport(user.userId, sportId);
    await this.prisma.dogSport.deleteMany({ where: { dogId, sportId } });
    return { unlinked: true };
  }

  // ── Competitions ─────────────────────────────────────────────────────────

  async listCompetitions(user: AuthenticatedUser, query: ListSportsQueryDto) {
    const where: Prisma.CompetitionWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.sportId ? { sportId: query.sportId } : {}),
      ...(query.status ? { status: query.status } : {}),
      ...(query.dateFrom || query.dateTo
        ? {
            competitionDate: {
              ...(query.dateFrom ? { gte: new Date(query.dateFrom) } : {}),
              ...(query.dateTo ? { lte: new Date(query.dateTo) } : {}),
            },
          }
        : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { location: { contains: query.search, mode: 'insensitive' } },
              { organisation: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.competition.findMany({
        where,
        include: { awards: { where: { isDeleted: false } } },
        orderBy: { competitionDate: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.competition.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createCompetition(user: AuthenticatedUser, dto: CreateCompetitionDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    const created = await this.prisma.competition.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        sportId: dto.sportId ?? null,
        name: dto.name.trim(),
        competitionDate: new Date(dto.competitionDate),
        location: dto.location?.trim() ?? '',
        organisation: dto.organisation?.trim() ?? '',
        level: dto.level?.trim() ?? '',
        result: dto.result?.trim() ?? '',
        placement: dto.placement?.trim() ?? '',
        judge: dto.judge?.trim() ?? '',
        notes: dto.notes?.trim() ?? '',
        customResults: (dto.customResults ?? []) as Prisma.InputJsonValue,
        reminderOffset: dto.reminderOffset ?? null,
        status: dto.status,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });

    await this.prisma.timelineEvent.upsert({
      where: {
        sourceType_sourceId: { sourceType: 'competition', sourceId: created.id },
      },
      create: {
        ownerUserId: user.userId,
        dogId: created.dogId,
        sourceType: 'competition',
        sourceId: created.id,
        category: 'Sport',
        title: created.name,
        timelineDate: created.competitionDate,
        hasTime: true,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
      update: {
        title: created.name,
        timelineDate: created.competitionDate,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    return created;
  }

  async updateCompetition(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateCompetitionDto,
  ) {
    const existing = await this.prisma.competition.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'COMPETITION_NOT_FOUND',
        message: 'Competition record not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.competition.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        competitionDate: dto.competitionDate
          ? new Date(dto.competitionDate)
          : undefined,
        location: dto.location?.trim(),
        organisation: dto.organisation?.trim(),
        level: dto.level?.trim(),
        result: dto.result?.trim(),
        placement: dto.placement?.trim(),
        judge: dto.judge?.trim(),
        notes: dto.notes?.trim(),
        customResults: dto.customResults
          ? (dto.customResults as Prisma.InputJsonValue)
          : undefined,
        status: dto.status,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteCompetition(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.competition.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'COMPETITION_NOT_FOUND',
        message: 'Competition record not found.',
      });
    }
    // Soft-delete preserves historical CompetitionAward qualifications/titles!
    const updated = await this.prisma.competition.update({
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

  // ── Qualifications, Titles & Awards ──────────────────────────────────────

  async listAwards(user: AuthenticatedUser, query: ListSportsQueryDto) {
    const where: Prisma.CompetitionAwardWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.search
        ? { title: { contains: query.search, mode: 'insensitive' } }
        : {}),
    };
    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.competitionAward.findMany({
        where,
        orderBy: { awardedAt: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.competitionAward.count({ where }),
    ]);
    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async createAward(user: AuthenticatedUser, dto: CreateCompetitionAwardDto) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    return this.prisma.competitionAward.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        competitionId: dto.competitionId ?? null,
        awardKind: dto.awardKind,
        title: dto.title.trim(),
        organisation: dto.organisation?.trim() ?? '',
        awardedAt: new Date(dto.awardedAt),
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async deleteAward(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.competitionAward.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'AWARD_NOT_FOUND',
        message: 'Qualification/title/award not found.',
      });
    }
    const updated = await this.prisma.competitionAward.update({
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

  private async findOwnedSport(ownerUserId: string, id: string) {
    const sport = await this.prisma.sport.findFirst({
      where: { id, ownerUserId, isDeleted: false },
    });
    if (!sport) {
      throw new NotFoundException({
        error_code: 'SPORT_NOT_FOUND',
        message: 'Sport not found.',
      });
    }
    return sport;
  }
}
