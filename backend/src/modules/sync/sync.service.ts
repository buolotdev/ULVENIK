import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AccountRole,
  ConflictStatus,
  EntitlementTier,
  Prisma,
} from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';
import {
  ConflictResolutionStrategy,
  ListConflictsQueryDto,
  ResolveConflictDto,
  SyncActionType,
  SyncEntityType,
  SyncOperationInputDto,
  SyncPullQueryDto,
  SyncPushDto,
} from './dto/sync.dto';
import {
  sanitizeSyncPayload,
  serializeForJson,
  SYNC_ENTITY_REGISTRY,
  trySafeAutoMerge,
} from './sync-entity-registry';

interface DynamicPrismaDelegate {
  findFirst(args: Record<string, unknown>): Promise<Record<string, unknown> | null>;
  findMany(args: Record<string, unknown>): Promise<Record<string, unknown>[]>;
  create(args: Record<string, unknown>): Promise<Record<string, unknown>>;
  update(args: Record<string, unknown>): Promise<Record<string, unknown>>;
}

export interface SyncOperationResult {
  operation_id: string;
  entity_type: SyncEntityType;
  record_id: string;
  status:
    | 'APPLIED'
    | 'AUTO_MERGED'
    | 'DUPLICATE_IGNORED'
    | 'CONFLICT'
    | 'REJECTED';
  record_version?: number;
  conflict_id?: string;
  cloud_snapshot?: Record<string, unknown>;
  error_code?: string;
  message?: string;
}

const TRAINER_PACK_ENTITIES = new Set<SyncEntityType>([
  SyncEntityType.TRAINER_CLIENT,
  SyncEntityType.HOMEWORK,
  SyncEntityType.TRAINER_NOTE,
  SyncEntityType.TRAINER_PROFILE,
]);

const SPORT_PACK_ENTITIES = new Set<SyncEntityType>([
  SyncEntityType.SPORT,
  SyncEntityType.COMPETITION,
  SyncEntityType.COMPETITION_AWARD,
]);

@Injectable()
export class SyncService {
  constructor(private readonly prisma: PrismaService) {}

  // ============================================================================
  // PUSH: IDEMPOTENT PRIORITY-ORDERED BATCH MUTATIONS + CONFLICT DETECTION
  // ============================================================================

  async push(user: AuthenticatedUser, dto: SyncPushDto) {
    const startedAt = new Date();
    const results: SyncOperationResult[] = [];

    // Sort by Priority (1 -> 2 -> 3), then clientTimestamp ascending (Part 3 pp. 7-8)
    const orderedOps = [...dto.operations].sort((a, b) => {
      const pDiff =
        SYNC_ENTITY_REGISTRY[a.entityType].priority -
        SYNC_ENTITY_REGISTRY[b.entityType].priority;
      if (pDiff !== 0) return pDiff;
      return (
        new Date(a.clientTimestamp).getTime() -
        new Date(b.clientTimestamp).getTime()
      );
    });

    let processedCount = 0;
    let failedCount = 0;
    let conflictCount = 0;

    for (const op of orderedOps) {
      const result = await this.processSingleOperation(user, op);
      results.push(result);
      if (result.status === 'APPLIED' || result.status === 'AUTO_MERGED') {
        processedCount++;
      } else if (result.status === 'CONFLICT') {
        conflictCount++;
      } else if (result.status === 'REJECTED') {
        failedCount++;
      }
    }

    const completedAt = new Date();

    await Promise.all([
      this.prisma.syncAuditRun.create({
        data: {
          ownerUserId: user.userId,
          deviceId: user.deviceId,
          startedAt,
          completedAt,
          recordsProcessed: processedCount,
          recordsFailed: failedCount,
          retryCount: dto.retryCount ?? 0,
          conflictCount,
        },
      }),
      this.touchDevice(user),
    ]);

    return {
      server_time: completedAt.toISOString(),
      summary: {
        total: orderedOps.length,
        applied: processedCount,
        conflicts: conflictCount,
        failed: failedCount,
      },
      results,
    };
  }

  // ============================================================================
  // PULL: CURSOR-BASED INCREMENTAL DELTA FEED (INCLUDES SOFT-DELETE TOMBSTONES)
  // ============================================================================

  async pull(user: AuthenticatedUser, query: SyncPullQueryDto) {
    const parsedCursor = this.parseCursor(query.cursor);
    const requestedEntities = this.resolveRequestedEntities(
      user,
      query.entities,
    );

    const perEntityLimit = Math.min(query.limit + 1, 501);
    const combined: Array<{
      entity_type: SyncEntityType;
      record_id: string;
      record_version: number;
      is_deleted: boolean;
      is_archived: boolean;
      updated_at: string;
      record: Record<string, unknown>;
    }> = [];

    for (const entityType of requestedEntities) {
      const descriptor = SYNC_ENTITY_REGISTRY[entityType];
      const delegate = this.getDelegate(descriptor.prismaModel);

      // Preserve simple { updatedAt: { gt } } filter when cursor has no keyset tie-breaker
      const rows = await delegate.findMany({
        where: parsedCursor.hasKeyset
          ? {
              ownerUserId: user.userId,
              updatedAt: { gte: parsedCursor.date },
            }
          : {
              ownerUserId: user.userId,
              updatedAt: { gt: parsedCursor.date },
            },
        orderBy: [{ updatedAt: 'asc' }, { id: 'asc' }],
        take: perEntityLimit,
      });

      for (const row of rows) {
        const updatedAt =
          row.updatedAt instanceof Date
            ? row.updatedAt.toISOString()
            : String(row.updatedAt);
        const recordId = String(row.id);

        if (parsedCursor.hasKeyset) {
          const ts = new Date(updatedAt).getTime();
          const cursorTs = parsedCursor.date.getTime();
          if (ts < cursorTs) continue;
          if (ts === cursorTs) {
            const cmpEntity = parsedCursor.entityType
              ? entityType.localeCompare(parsedCursor.entityType)
              : 0;
            if (cmpEntity < 0) continue;
            if (cmpEntity === 0 && parsedCursor.recordId && recordId <= parsedCursor.recordId) {
              continue;
            }
          }
        }

        combined.push({
          entity_type: entityType,
          record_id: recordId,
          record_version: Number(row.recordVersion ?? 1),
          is_deleted: Boolean(row.isDeleted),
          is_archived: Boolean(row.isArchived),
          updated_at: updatedAt,
          record: serializeForJson(row),
        });
      }
    }

    combined.sort((a, b) => {
      const timeDiff =
        new Date(a.updated_at).getTime() - new Date(b.updated_at).getTime();
      if (timeDiff !== 0) return timeDiff;
      const entityDiff = a.entity_type.localeCompare(b.entity_type);
      if (entityDiff !== 0) return entityDiff;
      return a.record_id.localeCompare(b.record_id);
    });

    const hasMore = combined.length > query.limit;
    const pageChanges = hasMore ? combined.slice(0, query.limit) : combined;
    const last = pageChanges[pageChanges.length - 1];
    const nextCursor = last
      ? `${last.updated_at}|${last.entity_type}|${last.record_id}`
      : (query.cursor ?? new Date().toISOString());

    const [openConflictsCount] = await Promise.all([
      this.prisma.syncConflict.count({
        where: { ownerUserId: user.userId, status: ConflictStatus.OPEN },
      }),
      this.touchDevice(user),
    ]);

    return {
      changes: pageChanges,
      next_cursor: nextCursor,
      has_more: hasMore,
      open_conflicts_count: openConflictsCount,
      entitlements: user.entitlements,
      server_time: new Date().toISOString(),
    };
  }

  private parseCursor(raw?: string): {
    date: Date;
    hasKeyset: boolean;
    entityType?: string;
    recordId?: string;
  } {
    if (!raw) {
      return { date: new Date(0), hasKeyset: false };
    }
    const parts = raw.split('|');
    const date = new Date(parts[0]);
    if (parts.length >= 3) {
      return {
        date,
        hasKeyset: true,
        entityType: parts[1],
        recordId: parts[2],
      };
    }
    if (parts.length === 2) {
      return {
        date,
        hasKeyset: true,
        recordId: parts[1],
      };
    }
    return { date, hasKeyset: false };
  }

  // ============================================================================
  // CONFLICTS: LIST & RESOLVE (KEEP LOCAL / KEEP CLOUD / MERGE MANUALLY)
  // ============================================================================

  async listConflicts(user: AuthenticatedUser, query: ListConflictsQueryDto) {
    const where: Prisma.SyncConflictWhereInput = {
      ownerUserId: user.userId,
      ...(query.status ? { status: query.status } : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.syncConflict.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take: query.limit,
      }),
      this.prisma.syncConflict.count({ where }),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async resolveConflict(
    user: AuthenticatedUser,
    conflictId: string,
    dto: ResolveConflictDto,
  ) {
    const conflict = await this.prisma.syncConflict.findFirst({
      where: {
        id: conflictId,
        ownerUserId: user.userId,
        status: ConflictStatus.OPEN,
      },
    });

    if (!conflict) {
      throw new NotFoundException({
        error_code: 'SYNC_CONFLICT_NOT_FOUND',
        message: 'Open sync conflict not found.',
      });
    }

    const entityType = conflict.entityType as SyncEntityType;
    const descriptor = SYNC_ENTITY_REGISTRY[entityType];
    if (!descriptor) {
      throw new BadRequestException({
        error_code: 'UNSUPPORTED_ENTITY_TYPE',
        message: `Unsupported conflict entity type: ${conflict.entityType}`,
      });
    }

    const delegate = this.getDelegate(descriptor.prismaModel);
    let resolvedRecord: Record<string, unknown> | null = null;
    let nextStatus: ConflictStatus;

    if (dto.strategy === ConflictResolutionStrategy.KEEP_CLOUD) {
      nextStatus = ConflictStatus.RESOLVED_CLOUD;
      resolvedRecord = await delegate.findFirst({
        where: { id: conflict.recordId, ownerUserId: user.userId },
      });
    } else if (dto.strategy === ConflictResolutionStrategy.KEEP_LOCAL) {
      nextStatus = ConflictStatus.RESOLVED_LOCAL;
      const localData = sanitizeSyncPayload(
        descriptor,
        (conflict.localSnapshot as Record<string, unknown>) ?? {},
      );
      resolvedRecord = await delegate.update({
        where: { id: conflict.recordId },
        data: {
          ...localData,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      });
    } else {
      if (!dto.mergedPayload || Object.keys(dto.mergedPayload).length === 0) {
        throw new BadRequestException({
          error_code: 'MERGED_PAYLOAD_REQUIRED',
          message:
            'mergedPayload is required when resolving a conflict with MERGE_MANUAL.',
        });
      }
      nextStatus = ConflictStatus.RESOLVED_MERGED;
      const mergedData = sanitizeSyncPayload(descriptor, dto.mergedPayload);
      resolvedRecord = await delegate.update({
        where: { id: conflict.recordId },
        data: {
          ...mergedData,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      });
    }

    const updatedConflict = await this.prisma.syncConflict.update({
      where: { id: conflict.id },
      data: {
        status: nextStatus,
        resolvedAt: new Date(),
      },
    });

    return {
      conflict_id: updatedConflict.id,
      status: updatedConflict.status,
      resolved_at: updatedConflict.resolvedAt?.toISOString(),
      record: resolvedRecord ? serializeForJson(resolvedRecord) : null,
    };
  }

  // ============================================================================
  // SYNC STATUS & AUDIT TELEMETRY (MORE Page 4 – Backup & Sync)
  // ============================================================================

  async getStatus(user: AuthenticatedUser) {
    const [recentRuns, openConflictsCount] = await Promise.all([
      this.prisma.syncAuditRun.findMany({
        where: { ownerUserId: user.userId },
        orderBy: { startedAt: 'desc' },
        take: 10,
      }),
      this.prisma.syncConflict.count({
        where: { ownerUserId: user.userId, status: ConflictStatus.OPEN },
      }),
    ]);

    return {
      server_time: new Date().toISOString(),
      open_conflicts_count: openConflictsCount,
      entitlements: user.entitlements,
      last_sync_at: recentRuns[0]?.completedAt?.toISOString() ?? null,
      recent_runs: recentRuns,
    };
  }

  // ============================================================================
  // INTERNAL ENGINE HELPERS
  // ============================================================================

  private async processSingleOperation(
    user: AuthenticatedUser,
    op: SyncOperationInputDto,
  ): Promise<SyncOperationResult> {
    // 1. Strict Operation ID idempotency check (Part 3 p. 6); allow retrying REJECTED ops
    const alreadyProcessed = await this.prisma.syncOperation.findUnique({
      where: { operationId: op.operationId },
    });
    if (alreadyProcessed && alreadyProcessed.status !== 'REJECTED') {
      return {
        operation_id: op.operationId,
        entity_type: op.entityType,
        record_id: op.recordId,
        status: 'DUPLICATE_IGNORED',
      };
    }

    // 2. Server-enforced Pack entitlement check (Part 4 pp. 9-10)
    try {
      this.assertEntityEntitled(user, op.entityType);
    } catch (err) {
      await this.recordOperation(user, op, 'REJECTED');
      return {
        operation_id: op.operationId,
        entity_type: op.entityType,
        record_id: op.recordId,
        status: 'REJECTED',
        error_code: 'PACK_ENTITLEMENT_REQUIRED',
        message:
          err instanceof Error ? err.message : 'Subscription pack required.',
      };
    }

    const descriptor = SYNC_ENTITY_REGISTRY[op.entityType];
    const delegate = this.getDelegate(descriptor.prismaModel);

    try {
      let existing = await delegate.findFirst({
        where: { id: op.recordId, ownerUserId: user.userId },
      });
      if (!existing && op.entityType === SyncEntityType.TRAINER_PROFILE) {
        existing = await delegate.findFirst({
          where: { ownerUserId: user.userId },
        });
      }

      // ── CREATE ───────────────────────────────────────────────────────────
      if (op.actionType === SyncActionType.CREATE) {
        if (existing) {
          if (
            existing.lastModifiedByDeviceId === user.deviceId &&
            !existing.isDeleted
          ) {
            const cleanData = sanitizeSyncPayload(descriptor, op.payload);
            const updated = await delegate.update({
              where: { id: existing.id },
              data: {
                ...cleanData,
                lastModifiedByDeviceId: user.deviceId,
                recordVersion: { increment: 1 },
              },
            });
            await this.recordOperation(user, op, 'APPLIED');
            return {
              operation_id: op.operationId,
              entity_type: op.entityType,
              record_id: String(existing.id),
              status: 'APPLIED',
              record_version: Number(updated.recordVersion ?? 1),
            };
          }

          // Record already exists from another device -> preserve conflict for user review
          const conflict = await this.createConflict(user, op, existing);
          await this.recordOperation(user, op, 'CONFLICT');
          return {
            operation_id: op.operationId,
            entity_type: op.entityType,
            record_id: op.recordId,
            status: 'CONFLICT',
            record_version: Number(existing.recordVersion ?? 1),
            conflict_id: conflict.id,
            cloud_snapshot: serializeForJson(existing),
          };
        }

        const cleanData = sanitizeSyncPayload(descriptor, op.payload);
        const created = await delegate.create({
          data: {
            ...cleanData,
            id: op.recordId,
            ownerUserId: user.userId,
            createdByDeviceId: user.deviceId,
            lastModifiedByDeviceId: user.deviceId,
            recordVersion: 1,
          },
        });

        await this.recordOperation(user, op, 'APPLIED');
        return {
          operation_id: op.operationId,
          entity_type: op.entityType,
          record_id: op.recordId,
          status: 'APPLIED',
          record_version: Number(created.recordVersion ?? 1),
        };
      }

      // ── UPDATE / ARCHIVE / DELETE require existing owned record ──────────
      if (!existing) {
        await this.recordOperation(user, op, 'REJECTED');
        return {
          operation_id: op.operationId,
          entity_type: op.entityType,
          record_id: op.recordId,
          status: 'REJECTED',
          error_code: 'RECORD_NOT_FOUND',
          message: 'Target record does not exist for this account.',
        };
      }

      const serverVersion = Number(existing.recordVersion ?? 1);

      // ── DELETE (Soft Delete) ─────────────────────────────────────────────
      if (op.actionType === SyncActionType.DELETE) {
        if (op.baseVersion < serverVersion && !existing.isDeleted) {
          const conflict = await this.createConflict(user, op, existing);
          await this.recordOperation(user, op, 'CONFLICT');
          return {
            operation_id: op.operationId,
            entity_type: op.entityType,
            record_id: op.recordId,
            status: 'CONFLICT',
            record_version: serverVersion,
            conflict_id: conflict.id,
            cloud_snapshot: serializeForJson(existing),
          };
        }

        const deleted = await delegate.update({
          where: { id: op.recordId },
          data: {
            isDeleted: true,
            deletedAt: new Date(),
            lastModifiedByDeviceId: user.deviceId,
            recordVersion: { increment: 1 },
          },
        });

        await this.recordOperation(user, op, 'APPLIED');
        return {
          operation_id: op.operationId,
          entity_type: op.entityType,
          record_id: op.recordId,
          status: 'APPLIED',
          record_version: Number(deleted.recordVersion ?? serverVersion + 1),
        };
      }

      // ── UPDATE or ARCHIVE ────────────────────────────────────────────────
      const cleanPatch =
        op.actionType === SyncActionType.ARCHIVE
          ? { isArchived: Boolean(op.payload?.isArchived ?? true) }
          : sanitizeSyncPayload(descriptor, op.payload);

      if (op.baseVersion < serverVersion) {
        // Attempt deterministic safe auto-merge if non-overlapping fields changed
        const safeMerged = trySafeAutoMerge(
          existing,
          cleanPatch,
          op.baseSnapshot,
        );

        if (!safeMerged) {
          const conflict = await this.createConflict(user, op, existing);
          await this.recordOperation(user, op, 'CONFLICT');
          return {
            operation_id: op.operationId,
            entity_type: op.entityType,
            record_id: op.recordId,
            status: 'CONFLICT',
            record_version: serverVersion,
            conflict_id: conflict.id,
            cloud_snapshot: serializeForJson(existing),
          };
        }

        const mergedRecord = await delegate.update({
          where: { id: op.recordId },
          data: {
            ...safeMerged,
            lastModifiedByDeviceId: user.deviceId,
            recordVersion: { increment: 1 },
          },
        });

        await this.recordOperation(user, op, 'APPLIED');
        return {
          operation_id: op.operationId,
          entity_type: op.entityType,
          record_id: op.recordId,
          status: 'AUTO_MERGED',
          record_version: Number(mergedRecord.recordVersion ?? serverVersion + 1),
        };
      }

      // Clean fast-forward version match
      const updated = await delegate.update({
        where: { id: op.recordId },
        data: {
          ...cleanPatch,
          lastModifiedByDeviceId: user.deviceId,
          recordVersion: { increment: 1 },
        },
      });

      await this.recordOperation(user, op, 'APPLIED');
      return {
        operation_id: op.operationId,
        entity_type: op.entityType,
        record_id: op.recordId,
        status: 'APPLIED',
        record_version: Number(updated.recordVersion ?? serverVersion + 1),
      };
    } catch {
      await this.recordOperation(user, op, 'REJECTED');
      return {
        operation_id: op.operationId,
        entity_type: op.entityType,
        record_id: op.recordId,
        status: 'REJECTED',
        error_code: 'SYNC_OPERATION_FAILED',
        message: 'Operation could not be applied cleanly.',
      };
    }
  }

  private async createConflict(
    user: AuthenticatedUser,
    op: SyncOperationInputDto,
    cloudRecord: Record<string, unknown>,
  ) {
    return this.prisma.syncConflict.create({
      data: {
        ownerUserId: user.userId,
        entityType: op.entityType,
        recordId: op.recordId,
        deviceId: user.deviceId,
        baseVersion: op.baseVersion,
        serverVersion: Number(cloudRecord.recordVersion ?? 1),
        localSnapshot: serializeForJson(
          op.payload ?? { actionType: op.actionType },
        ) as Prisma.InputJsonValue,
        cloudSnapshot: serializeForJson(cloudRecord) as Prisma.InputJsonValue,
        status: ConflictStatus.OPEN,
      },
    });
  }

  private async recordOperation(
    user: AuthenticatedUser,
    op: SyncOperationInputDto,
    status: 'APPLIED' | 'CONFLICT' | 'REJECTED',
  ) {
    // Do not lock idempotency on REJECTED operations so transient or
    // client-repaired retries with the same operationId can still apply.
    if (status === 'REJECTED') return;
    await this.prisma.syncOperation.create({
      data: {
        operationId: op.operationId,
        ownerUserId: user.userId,
        deviceId: user.deviceId,
        entityType: op.entityType,
        recordId: op.recordId,
        actionType: op.actionType,
        status,
      },
    });
  }

  private assertEntityEntitled(
    user: AuthenticatedUser,
    entityType: SyncEntityType,
  ) {
    if (user.role === AccountRole.ADMIN) return;
    if (
      TRAINER_PACK_ENTITIES.has(entityType) &&
      !user.entitlements.includes(EntitlementTier.TRAINER_PACK)
    ) {
      throw new ForbiddenException(
        'Trainer Pack entitlement is required to sync trainer records.',
      );
    }
    if (
      SPORT_PACK_ENTITIES.has(entityType) &&
      !user.entitlements.includes(EntitlementTier.SPORT_PACK)
    ) {
      throw new ForbiddenException(
        'Sport Pack entitlement is required to sync sport competition records.',
      );
    }
  }

  private resolveRequestedEntities(
    user: AuthenticatedUser,
    entitiesParam?: string,
  ): SyncEntityType[] {
    const allAllowed = (Object.values(SyncEntityType) as SyncEntityType[]).filter(
      (et) => {
        if (user.role === AccountRole.ADMIN) return true;
        if (
          TRAINER_PACK_ENTITIES.has(et) &&
          !user.entitlements.includes(EntitlementTier.TRAINER_PACK)
        ) {
          return false;
        }
        if (
          SPORT_PACK_ENTITIES.has(et) &&
          !user.entitlements.includes(EntitlementTier.SPORT_PACK)
        ) {
          return false;
        }
        return true;
      },
    );

    if (!entitiesParam) return allAllowed;

    const requested = new Set(
      entitiesParam
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean),
    );
    return allAllowed.filter((et) => requested.has(et));
  }

  private getDelegate(model: keyof PrismaService): DynamicPrismaDelegate {
    return this.prisma[model] as unknown as DynamicPrismaDelegate;
  }

  private async touchDevice(user: AuthenticatedUser) {
    try {
      await this.prisma.trustedDevice.updateMany({
        where: { id: user.deviceId, userId: user.userId },
        data: { lastActiveAt: new Date() },
      });
    } catch {
      // Non-critical telemetry update
    }
  }
}
