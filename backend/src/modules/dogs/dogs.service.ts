import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { assertOptimisticVersion } from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import { CreateDogDto, ListDogsQueryDto, UpdateDogDto } from './dto/dog.dto';

@Injectable()
export class DogsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(user: AuthenticatedUser, query: ListDogsQueryDto) {
    const where: Prisma.DogWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      ...(query.isArchived !== undefined
        ? { isArchived: query.isArchived }
        : { isArchived: false }),
      ...(query.isClientDog !== undefined
        ? { isClientDog: query.isClientDog }
        : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { breed: { contains: query.search, mode: 'insensitive' } },
              {
                externalOwnerName: {
                  contains: query.search,
                  mode: 'insensitive',
                },
              },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.dog.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.dog.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getById(user: AuthenticatedUser, id: string) {
    const dog = await this.prisma.dog.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!dog) {
      throw new NotFoundException({
        error_code: 'DOG_NOT_FOUND',
        message: 'Dog profile not found.',
      });
    }
    return dog;
  }

  async create(user: AuthenticatedUser, dto: CreateDogDto) {
    return this.prisma.dog.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        name: dto.name.trim(),
        breed: dto.breed?.trim() ?? '',
        dateOfBirth: dto.dateOfBirth ? new Date(dto.dateOfBirth) : null,
        ageLabel: dto.ageLabel?.trim() ?? '',
        sex: dto.sex?.trim() ?? '',
        heroMediaId: dto.heroMediaId ?? null,
        coverCrop: dto.coverCrop
          ? ({ ...dto.coverCrop } as Prisma.InputJsonValue)
          : Prisma.JsonNull,
        healthSummary: dto.healthSummary
          ? (dto.healthSummary as Prisma.InputJsonValue)
          : Prisma.JsonNull,
        isClientDog: dto.isClientDog ?? false,
        externalOwnerName: dto.externalOwnerName?.trim() ?? null,
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async update(user: AuthenticatedUser, id: string, dto: UpdateDogDto) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.dog.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        breed: dto.breed?.trim(),
        dateOfBirth:
          dto.dateOfBirth === undefined
            ? undefined
            : dto.dateOfBirth === null
              ? null
              : new Date(dto.dateOfBirth),
        ageLabel: dto.ageLabel?.trim(),
        sex: dto.sex?.trim(),
        heroMediaId: dto.heroMediaId,
        coverCrop:
          dto.coverCrop === undefined
            ? undefined
            : dto.coverCrop === null
              ? Prisma.JsonNull
              : ({ ...dto.coverCrop } as Prisma.InputJsonValue),
        healthSummary:
          dto.healthSummary === undefined
            ? undefined
            : dto.healthSummary === null
              ? Prisma.JsonNull
              : (dto.healthSummary as Prisma.InputJsonValue),
        isClientDog: dto.isClientDog,
        externalOwnerName:
          dto.externalOwnerName === undefined
            ? undefined
            : dto.externalOwnerName?.trim() ?? null,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async toggleArchive(
    user: AuthenticatedUser,
    id: string,
    dto: ArchiveToggleDto,
  ) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.dog.update({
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
    const updated = await this.prisma.dog.update({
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
