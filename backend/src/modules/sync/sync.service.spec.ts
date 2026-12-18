import { AccountRole, ConflictStatus, EntitlementTier } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { PrismaService } from '../../database/prisma.service';
import {
  ConflictResolutionStrategy,
  SyncActionType,
  SyncEntityType,
} from './dto/sync.dto';
import { SyncService } from './sync.service';

describe('SyncService (Milestone 3)', () => {
  let service: SyncService;
  let dogs: Map<string, any>;
  let media: Map<string, any>;
  let operations: Map<string, any>;
  let conflicts: Map<string, any>;
  let auditRuns: any[];
  let executionOrder: string[];

  const user: AuthenticatedUser = {
    userId: 'aaaa1111-1111-4111-8111-111111111111',
    email: 'handler@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd1111-1111-4111-8111-111111111111',
    entitlements: [EntitlementTier.CORE],
  };

  function makeDelegate(map: Map<string, any>, label: string) {
    return {
      findFirst: jest.fn(({ where }) => {
        const row = map.get(where.id);
        if (!row || row.ownerUserId !== where.ownerUserId) {
          return Promise.resolve(null);
        }
        return Promise.resolve({ ...row });
      }),
      findMany: jest.fn(({ where }) => {
        const gt = where.updatedAt?.gt ? new Date(where.updatedAt.gt).getTime() : null;
        const gte = where.updatedAt?.gte ? new Date(where.updatedAt.gte).getTime() : null;
        const rows = Array.from(map.values()).filter((r) => {
          if (r.ownerUserId !== where.ownerUserId) return false;
          const ts = new Date(r.updatedAt).getTime();
          if (gt !== null) return ts > gt;
          if (gte !== null) return ts >= gte;
          return true;
        });
        rows.sort((a, b) => {
          const td = new Date(a.updatedAt).getTime() - new Date(b.updatedAt).getTime();
          return td !== 0 ? td : String(a.id).localeCompare(String(b.id));
        });
        return Promise.resolve(rows.map((r) => ({ ...r })));
      }),
      create: jest.fn(({ data }) => {
        executionOrder.push(`${label}:CREATE:${data.id}`);
        const now = new Date();
        const row = {
          ...data,
          recordVersion: data.recordVersion ?? 1,
          isArchived: false,
          isDeleted: false,
          deletedAt: null,
          createdAt: now,
          updatedAt: now,
        };
        map.set(row.id, row);
        return Promise.resolve({ ...row });
      }),
      update: jest.fn(({ where, data }) => {
        executionOrder.push(`${label}:UPDATE:${where.id}`);
        const row = map.get(where.id);
        const nextVersion =
          data.recordVersion?.increment !== undefined
            ? row.recordVersion + data.recordVersion.increment
            : row.recordVersion;
        const updated = {
          ...row,
          ...data,
          recordVersion: nextVersion,
          updatedAt: new Date(Date.now() + 50),
        };
        map.set(where.id, updated);
        return Promise.resolve({ ...updated });
      }),
    };
  }

  beforeEach(() => {
    dogs = new Map();
    media = new Map();
    operations = new Map();
    conflicts = new Map();
    auditRuns = [];
    executionOrder = [];

    const emptyDelegate = makeDelegate(new Map(), 'other');

    const prismaMock = {
      dog: makeDelegate(dogs, 'dog'),
      media: makeDelegate(media, 'media'),
      session: emptyDelegate,
      healthRecord: emptyDelegate,
      healthReminder: emptyDelegate,
      goal: emptyDelegate,
      timelineEvent: emptyDelegate,
      milestone: emptyDelegate,
      smartCollection: emptyDelegate,
      libraryItem: emptyDelegate,
      skillExercise: emptyDelegate,
      scActivity: emptyDelegate,
      sport: emptyDelegate,
      competition: emptyDelegate,
      competitionAward: emptyDelegate,
      trainerClient: emptyDelegate,
      homework: emptyDelegate,
      trainerNote: emptyDelegate,
      trainerProfile: emptyDelegate,
      mediaCollection: emptyDelegate,
      syncOperation: {
        findUnique: jest.fn(({ where }) =>
          Promise.resolve(operations.get(where.operationId) ?? null),
        ),
        create: jest.fn(({ data }) => {
          operations.set(data.operationId, data);
          return Promise.resolve(data);
        }),
      },
      syncConflict: {
        create: jest.fn(({ data }) => {
          const id = `cf-${conflicts.size + 1}`;
          const row = { id, ...data, createdAt: new Date(), resolvedAt: null };
          conflicts.set(id, row);
          return Promise.resolve({ ...row });
        }),
        findFirst: jest.fn(({ where }) => {
          const row = conflicts.get(where.id);
          if (!row || row.ownerUserId !== where.ownerUserId) {
            return Promise.resolve(null);
          }
          if (where.status && row.status !== where.status) {
            return Promise.resolve(null);
          }
          return Promise.resolve({ ...row });
        }),
        findMany: jest.fn(() => Promise.resolve(Array.from(conflicts.values()))),
        count: jest.fn(({ where }) => {
          const cnt = Array.from(conflicts.values()).filter(
            (c) =>
              c.ownerUserId === where.ownerUserId &&
              (!where.status || c.status === where.status),
          ).length;
          return Promise.resolve(cnt);
        }),
        update: jest.fn(({ where, data }) => {
          const row = conflicts.get(where.id);
          Object.assign(row, data);
          conflicts.set(where.id, row);
          return Promise.resolve({ ...row });
        }),
      },
      syncAuditRun: {
        create: jest.fn(({ data }) => {
          auditRuns.push(data);
          return Promise.resolve({ id: 'run-1', ...data });
        }),
        findMany: jest.fn(() => Promise.resolve(auditRuns)),
      },
      trustedDevice: {
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
    } as unknown as PrismaService;

    service = new SyncService(prismaMock);
  });

  it('orders operations by priority (Dog before Media) and deduplicates retried Operation IDs', async () => {
    const dogId = '11111111-1111-4111-8111-111111111111';
    const mediaId = '22222222-2222-4222-8222-222222222222';
    const opDog = 'op-dog-1';
    const opMedia = 'op-media-1';

    // Send Media (Priority 3) BEFORE Dog (Priority 1)
    const firstPush = await service.push(user, {
      operations: [
        {
          operationId: opMedia,
          entityType: SyncEntityType.MEDIA,
          recordId: mediaId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:00.000Z',
          payload: { title: 'Park Video' },
        },
        {
          operationId: opDog,
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:05.000Z',
          payload: { name: 'Murphy', breed: 'Golden Retriever' },
        },
      ],
    });

    expect(executionOrder[0]).toBe(`dog:CREATE:${dogId}`);
    expect(executionOrder[1]).toBe(`media:CREATE:${mediaId}`);
    expect(firstPush.summary.applied).toBe(2);
    expect(auditRuns).toHaveLength(1);

    // Retry same Operation ID -> DUPLICATE_IGNORED, zero extra writes
    const retryPush = await service.push(user, {
      operations: [
        {
          operationId: opDog,
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:05.000Z',
          payload: { name: 'Murphy', breed: 'Golden Retriever' },
        },
      ],
    });

    expect(retryPush.results[0].status).toBe('DUPLICATE_IGNORED');
    expect(executionOrder).toHaveLength(2);
  });

  it('auto-merges disjoint field edits and creates preserved SyncConflict on destructive collisions', async () => {
    const dogId = '33333333-3333-4333-8333-333333333333';
    await service.push(user, {
      operations: [
        {
          operationId: 'op-create',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:00.000Z',
          payload: { name: 'Murphy', breed: 'Golden Retriever', sex: 'Male' },
        },
      ],
    });

    // Device A updates `breed` -> server is now version 2
    await service.push(user, {
      operations: [
        {
          operationId: 'op-dev-a',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.UPDATE,
          baseVersion: 1,
          clientTimestamp: '2026-12-01T10:01:00.000Z',
          payload: { breed: 'Working Golden Retriever' },
        },
      ],
    });

    // Device B (stale baseVersion 1) updates disjoint field `ageLabel` with baseSnapshot -> AUTO_MERGED!
    const autoMerged = await service.push(user, {
      operations: [
        {
          operationId: 'op-dev-b-disjoint',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.UPDATE,
          baseVersion: 1,
          clientTimestamp: '2026-12-01T10:02:00.000Z',
          payload: { ageLabel: '3 yrs' },
          baseSnapshot: { ageLabel: undefined },
        },
      ],
    });

    expect(autoMerged.results[0].status).toBe('AUTO_MERGED');
    expect(dogs.get(dogId).breed).toBe('Working Golden Retriever');
    expect(dogs.get(dogId).ageLabel).toBe('3 yrs');
    expect(dogs.get(dogId).recordVersion).toBe(3);

    // Device C (stale baseVersion 1) edits `breed` destructively -> CONFLICT preserved!
    const conflictPush = await service.push(user, {
      operations: [
        {
          operationId: 'op-dev-c-conflict',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.UPDATE,
          baseVersion: 1,
          clientTimestamp: '2026-12-01T10:03:00.000Z',
          payload: { breed: 'Show Golden Retriever' },
          baseSnapshot: { breed: 'Golden Retriever' },
        },
      ],
    });

    expect(conflictPush.results[0].status).toBe('CONFLICT');
    const conflictId = conflictPush.results[0].conflict_id!;
    expect(conflictId).toBeDefined();
    // Server data was NOT silently overwritten
    expect(dogs.get(dogId).breed).toBe('Working Golden Retriever');

    // User resolves manually with MERGE_MANUAL
    const resolved = await service.resolveConflict(user, conflictId, {
      strategy: ConflictResolutionStrategy.MERGE_MANUAL,
      mergedPayload: { breed: 'Dual-Purpose Golden Retriever' },
    });

    expect(resolved.status).toBe(ConflictStatus.RESOLVED_MERGED);
    expect(dogs.get(dogId).breed).toBe('Dual-Purpose Golden Retriever');
    expect(dogs.get(dogId).recordVersion).toBe(4);
  });

  it('rejects Trainer Pack sync operations when user lacks TRAINER_PACK entitlement and pulls soft-delete tombstones', async () => {
    const res = await service.push(user, {
      operations: [
        {
          operationId: 'op-trainer-unentitled',
          entityType: SyncEntityType.TRAINER_CLIENT,
          recordId: '44444444-4444-4444-8444-444444444444',
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:00.000Z',
          payload: { name: 'Client One' },
        },
      ],
    });

    expect(res.results[0].status).toBe('REJECTED');
    expect(res.results[0].error_code).toBe('PACK_ENTITLEMENT_REQUIRED');

    // Create + soft delete a Dog and verify /sync/pull returns the tombstone
    const dogId = '55555555-5555-4555-8555-555555555555';
    await service.push(user, {
      operations: [
        {
          operationId: 'op-del-create',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:00.000Z',
          payload: { name: 'Luna' },
        },
      ],
    });

    await service.push(user, {
      operations: [
        {
          operationId: 'op-del-soft',
          entityType: SyncEntityType.DOG,
          recordId: dogId,
          actionType: SyncActionType.DELETE,
          baseVersion: 1,
          clientTimestamp: '2026-12-01T10:05:00.000Z',
        },
      ],
    });

    const pulled = await service.pull(user, {
      limit: 50,
      entities: 'dog',
    });

    expect(pulled.changes).toHaveLength(1);
    expect(pulled.changes[0].record_id).toBe(dogId);
    expect(pulled.changes[0].is_deleted).toBe(true);
    expect(pulled.next_cursor).toBeDefined();
  });

  it('treats repeated CREATE from the same device as idempotent update instead of self-conflict', async () => {
    const recordId = '66666666-6666-4666-8666-666666666666';
    const res1 = await service.push(user, {
      operations: [
        {
          operationId: 'op-same-dev-create-1',
          entityType: SyncEntityType.DOG,
          recordId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:00.000Z',
          payload: { name: 'Brouno', breed: 'German Shepherd' },
        },
        {
          operationId: 'op-same-dev-create-2',
          entityType: SyncEntityType.DOG,
          recordId,
          actionType: SyncActionType.CREATE,
          baseVersion: 0,
          clientTimestamp: '2026-12-01T10:00:05.000Z',
          payload: { name: 'Brouno', breed: 'Working Line GSD' },
        },
      ],
    });

    expect(res1.results.map((r) => r.status)).toEqual(['APPLIED', 'APPLIED']);
    expect(res1.results[1].record_version).toBe(2);
    expect(dogs.get(recordId)?.breed).toBe('Working Line GSD');
    expect(conflicts.size).toBe(0);
  });

  it('paginates with composite keyset cursor without skipping identical-timestamp records', async () => {
    const sharedTs = new Date('2026-12-05T14:00:00.000Z');
    dogs.set('11111111-1111-4111-8111-111111111111', {
      id: '11111111-1111-4111-8111-111111111111',
      ownerUserId: user.userId,
      name: 'Alpha',
      recordVersion: 1,
      isDeleted: false,
      isArchived: false,
      updatedAt: sharedTs,
    });
    dogs.set('22222222-2222-4222-8222-222222222222', {
      id: '22222222-2222-4222-8222-222222222222',
      ownerUserId: user.userId,
      name: 'Beta',
      recordVersion: 1,
      isDeleted: false,
      isArchived: false,
      updatedAt: sharedTs,
    });

    const page1 = await service.pull(user, { limit: 1, entities: 'dog' });
    expect(page1.changes).toHaveLength(1);
    expect(page1.changes[0].record_id).toBe('11111111-1111-4111-8111-111111111111');
    expect(page1.has_more).toBe(true);
    expect(page1.next_cursor).toContain('|dog|11111111-1111-4111-8111-111111111111');

    const page2 = await service.pull(user, {
      limit: 1,
      entities: 'dog',
      cursor: page1.next_cursor,
    });
    expect(page2.changes).toHaveLength(1);
    expect(page2.changes[0].record_id).toBe('22222222-2222-4222-8222-222222222222');
    expect(page2.has_more).toBe(false);
  });
});
