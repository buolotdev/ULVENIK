import { ConflictException, NotFoundException } from '@nestjs/common';
import { AccountRole, EntitlementTier } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { PrismaService } from '../../database/prisma.service';
import { DogsService } from './dogs.service';
import { ListDogsQueryDto } from './dto/dog.dto';

describe('DogsService (Milestone 2)', () => {
  let service: DogsService;
  let store: Map<string, any>;

  const userA: AuthenticatedUser = {
    userId: 'aaaa1111-1111-4111-8111-111111111111',
    email: 'a@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd1111-1111-4111-8111-111111111111',
    entitlements: [EntitlementTier.CORE],
  };

  const userB: AuthenticatedUser = {
    userId: 'bbbb2222-2222-4222-8222-222222222222',
    email: 'b@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd2222-2222-4222-8222-222222222222',
    entitlements: [EntitlementTier.CORE],
  };

  beforeEach(() => {
    store = new Map();
    const prismaMock = {
      dog: {
        create: jest.fn(({ data }) => {
          const id = data.id ?? '11111111-2222-4333-8444-555555555555';
          const row = {
            ...data,
            id,
            recordVersion: 1,
            isArchived: false,
            isDeleted: false,
            deletedAt: null,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          store.set(id, row);
          return Promise.resolve({ ...row });
        }),
        findFirst: jest.fn(({ where }) => {
          const row = store.get(where.id);
          if (
            !row ||
            row.ownerUserId !== where.ownerUserId ||
            row.isDeleted !== where.isDeleted
          ) {
            return Promise.resolve(null);
          }
          return Promise.resolve({ ...row });
        }),
        findMany: jest.fn(({ where }) => {
          const rows = Array.from(store.values()).filter(
            (r) =>
              r.ownerUserId === where.ownerUserId &&
              r.isDeleted === where.isDeleted &&
              r.isArchived === where.isArchived,
          );
          return Promise.resolve(rows);
        }),
        count: jest.fn(({ where }) => {
          const count = Array.from(store.values()).filter(
            (r) =>
              r.ownerUserId === where.ownerUserId &&
              r.isDeleted === where.isDeleted &&
              r.isArchived === where.isArchived,
          ).length;
          return Promise.resolve(count);
        }),
        update: jest.fn(({ where, data }) => {
          const row = store.get(where.id);
          const nextVersion =
            data.recordVersion?.increment !== undefined
              ? row.recordVersion + data.recordVersion.increment
              : row.recordVersion;
          const updated = {
            ...row,
            ...data,
            recordVersion: nextVersion,
            updatedAt: new Date(),
          };
          store.set(where.id, updated);
          return Promise.resolve({ ...updated });
        }),
      },
    } as unknown as PrismaService;

    service = new DogsService(prismaMock);
  });

  it('enforces ownership isolation, optimistic locking, archive, and soft delete', async () => {
    const dog = await service.create(userA, {
      name: 'Murphy',
      breed: 'Golden Retriever',
      sex: 'Male',
    });

    expect(dog.recordVersion).toBe(1);

    // User B cannot access User A's dog
    await expect(service.getById(userB, dog.id)).rejects.toThrow(
      NotFoundException,
    );

    // Stale expectedRecordVersion throws 409 VERSION_CONFLICT
    await expect(
      service.update(userA, dog.id, {
        name: 'Murphy Updated',
        expectedRecordVersion: 99,
      }),
    ).rejects.toThrow(ConflictException);

    // Valid version succeeds and increments recordVersion to 2
    const updated = await service.update(userA, dog.id, {
      name: 'Murphy Updated',
      expectedRecordVersion: 1,
    });
    expect(updated.name).toBe('Murphy Updated');
    expect(updated.recordVersion).toBe(2);

    // Archive hides from default active list
    await service.toggleArchive(userA, dog.id, { isArchived: true });
    const activeList = await service.list(userA, new ListDogsQueryDto());
    expect(activeList.items).toHaveLength(0);
    expect(activeList.pagination.total_records).toBe(0);

    // Soft delete marks isDeleted=true and increments recordVersion
    const deleted = await service.softDelete(userA, dog.id);
    expect(deleted.is_deleted).toBe(true);
    await expect(service.getById(userA, dog.id)).rejects.toThrow(
      NotFoundException,
    );
  });
});
