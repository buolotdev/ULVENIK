import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { assertOptimisticVersion } from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import {
  CreateLibraryItemDto,
  ListLibraryQueryDto,
  UpdateLibraryItemDto,
} from './dto/library.dto';

@Injectable()
export class LibraryService {
  constructor(private readonly prisma: PrismaService) {}

  async list(user: AuthenticatedUser, query: ListLibraryQueryDto) {
    const where: Prisma.LibraryItemWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      isArchived: query.isArchived ?? false,
      ...(query.kind ? { kind: query.kind } : {}),
      ...(query.category
        ? { category: { equals: query.category, mode: 'insensitive' } }
        : {}),
      ...(query.search
        ? {
            OR: [
              { name: { contains: query.search, mode: 'insensitive' } },
              { category: { contains: query.search, mode: 'insensitive' } },
              { notes: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.libraryItem.findMany({
        where,
        orderBy: { [query.sortBy]: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.libraryItem.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getById(user: AuthenticatedUser, id: string) {
    const item = await this.prisma.libraryItem.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!item) {
      throw new NotFoundException({
        error_code: 'LIBRARY_ITEM_NOT_FOUND',
        message: 'Library item not found.',
      });
    }
    return item;
  }

  async create(user: AuthenticatedUser, dto: CreateLibraryItemDto) {
    return this.prisma.libraryItem.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        kind: dto.kind,
        name: dto.name.trim(),
        category: dto.category?.trim() ?? '',
        icon: dto.icon?.trim() ?? '',
        colour: dto.colour?.trim() ?? '',
        notes: dto.notes?.trim() ?? '',
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async update(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateLibraryItemDto,
  ) {
    const existing = await this.getById(user, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    return this.prisma.libraryItem.update({
      where: { id: existing.id },
      data: {
        name: dto.name?.trim(),
        category: dto.category?.trim(),
        icon: dto.icon?.trim(),
        colour: dto.colour?.trim(),
        notes: dto.notes?.trim(),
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
    return this.prisma.libraryItem.update({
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
    const updated = await this.prisma.libraryItem.update({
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
