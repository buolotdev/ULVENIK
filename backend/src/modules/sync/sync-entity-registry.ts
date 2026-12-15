import { PrismaService } from '../../database/prisma.service';
import { SyncEntityType } from './dto/sync.dto';

export interface SyncEntityDescriptor {
  entityType: SyncEntityType;
  priority: 1 | 2 | 3;
  prismaModel: keyof PrismaService;
  /** Whitelisted domain fields allowed in client sync payloads (prevents overwriting ownerUserId/id/recordVersion). */
  allowedFields: readonly string[];
  /** Date fields that should be converted from ISO strings into Date instances. */
  dateFields: readonly string[];
}

export const SYNC_ENTITY_REGISTRY: Record<SyncEntityType, SyncEntityDescriptor> = {
  // ── Priority 1 (Highest): Dogs, Sessions, Health, Goals ──────────────────
  [SyncEntityType.DOG]: {
    entityType: SyncEntityType.DOG,
    priority: 1,
    prismaModel: 'dog',
    allowedFields: [
      'name',
      'breed',
      'dateOfBirth',
      'ageLabel',
      'sex',
      'heroMediaId',
      'coverCrop',
      'healthSummary',
      'isClientDog',
      'externalOwnerName',
      'lastActiveAt',
      'isArchived',
    ],
    dateFields: ['dateOfBirth', 'lastActiveAt'],
  },
  [SyncEntityType.SESSION]: {
    entityType: SyncEntityType.SESSION,
    priority: 1,
    prismaModel: 'session',
    allowedFields: [
      'dogId',
      'sportId',
      'sessionType',
      'name',
      'sessionDate',
      'durationMinutes',
      'rating',
      'weather',
      'location',
      'notes',
      'structuredEntries',
      'isDraft',
      'isArchived',
    ],
    dateFields: ['sessionDate'],
  },
  [SyncEntityType.HEALTH_RECORD]: {
    entityType: SyncEntityType.HEALTH_RECORD,
    priority: 1,
    prismaModel: 'healthRecord',
    allowedFields: [
      'dogId',
      'category',
      'area',
      'title',
      'recordedAt',
      'recordedTimeLabel',
      'numericValue',
      'unit',
      'fields',
      'notes',
      'isArchived',
    ],
    dateFields: ['recordedAt'],
  },
  [SyncEntityType.HEALTH_REMINDER]: {
    entityType: SyncEntityType.HEALTH_REMINDER,
    priority: 1,
    prismaModel: 'healthReminder',
    allowedFields: [
      'dogId',
      'title',
      'category',
      'dueAt',
      'hasTime',
      'repeatRule',
      'linkedRecordId',
      'notifyOffset',
      'notes',
      'isCompleted',
      'completedAt',
      'isArchived',
    ],
    dateFields: ['dueAt', 'completedAt'],
  },
  [SyncEntityType.GOAL]: {
    entityType: SyncEntityType.GOAL,
    priority: 1,
    prismaModel: 'goal',
    allowedFields: [
      'dogId',
      'skillExerciseId',
      'scActivityId',
      'title',
      'category',
      'trackingMode',
      'targetUnit',
      'targetValue',
      'currentValue',
      'status',
      'priority',
      'dueDate',
      'description',
      'notes',
      'linkedRecordIds',
      'completedAt',
      'isArchived',
    ],
    dateFields: ['dueDate', 'completedAt'],
  },

  // ── Priority 2 (Medium): Timeline, Libraries, Activities, Packs ──────────
  [SyncEntityType.TIMELINE_EVENT]: {
    entityType: SyncEntityType.TIMELINE_EVENT,
    priority: 2,
    prismaModel: 'timelineEvent',
    allowedFields: [
      'dogId',
      'sourceType',
      'sourceId',
      'category',
      'title',
      'timelineDate',
      'hasTime',
      'isFavourite',
      'durationMinutes',
      'isArchived',
    ],
    dateFields: ['timelineDate'],
  },
  [SyncEntityType.MILESTONE]: {
    entityType: SyncEntityType.MILESTONE,
    priority: 2,
    prismaModel: 'milestone',
    allowedFields: [
      'dogId',
      'title',
      'milestoneDate',
      'timeLabel',
      'notes',
      'isArchived',
    ],
    dateFields: ['milestoneDate'],
  },
  [SyncEntityType.SMART_COLLECTION]: {
    entityType: SyncEntityType.SMART_COLLECTION,
    priority: 2,
    prismaModel: 'smartCollection',
    allowedFields: [
      'name',
      'categoryFilter',
      'mediaOnly',
      'minMinutes',
      'isPinned',
      'isArchived',
    ],
    dateFields: [],
  },
  [SyncEntityType.LIBRARY_ITEM]: {
    entityType: SyncEntityType.LIBRARY_ITEM,
    priority: 2,
    prismaModel: 'libraryItem',
    allowedFields: ['kind', 'name', 'category', 'icon', 'colour', 'notes', 'isArchived'],
    dateFields: [],
  },
  [SyncEntityType.SKILL_EXERCISE]: {
    entityType: SyncEntityType.SKILL_EXERCISE,
    priority: 2,
    prismaModel: 'skillExercise',
    allowedFields: ['dogId', 'skillId', 'kind', 'name', 'description', 'notes', 'isArchived'],
    dateFields: [],
  },
  [SyncEntityType.SC_ACTIVITY]: {
    entityType: SyncEntityType.SC_ACTIVITY,
    priority: 2,
    prismaModel: 'scActivity',
    allowedFields: [
      'dogId',
      'name',
      'description',
      'measures',
      'measureUnits',
      'isArchived',
    ],
    dateFields: [],
  },
  [SyncEntityType.SPORT]: {
    entityType: SyncEntityType.SPORT,
    priority: 2,
    prismaModel: 'sport',
    allowedFields: ['name', 'description', 'notes', 'settings', 'isArchived'],
    dateFields: [],
  },
  [SyncEntityType.COMPETITION]: {
    entityType: SyncEntityType.COMPETITION,
    priority: 2,
    prismaModel: 'competition',
    allowedFields: [
      'dogId',
      'sportId',
      'name',
      'competitionDate',
      'location',
      'organisation',
      'level',
      'result',
      'placement',
      'judge',
      'notes',
      'customResults',
      'reminderOffset',
      'status',
      'isArchived',
    ],
    dateFields: ['competitionDate'],
  },
  [SyncEntityType.COMPETITION_AWARD]: {
    entityType: SyncEntityType.COMPETITION_AWARD,
    priority: 2,
    prismaModel: 'competitionAward',
    allowedFields: [
      'dogId',
      'competitionId',
      'awardKind',
      'title',
      'organisation',
      'awardedAt',
      'notes',
      'isArchived',
    ],
    dateFields: ['awardedAt'],
  },
  [SyncEntityType.TRAINER_CLIENT]: {
    entityType: SyncEntityType.TRAINER_CLIENT,
    priority: 2,
    prismaModel: 'trainerClient',
    allowedFields: [
      'linkedClientAccountId',
      'name',
      'email',
      'phone',
      'clientSince',
      'isActive',
      'isPinned',
      'isArchived',
    ],
    dateFields: ['clientSince'],
  },
  [SyncEntityType.HOMEWORK]: {
    entityType: SyncEntityType.HOMEWORK,
    priority: 2,
    prismaModel: 'homework',
    allowedFields: [
      'trainerClientId',
      'dogId',
      'title',
      'instructions',
      'dueDate',
      'progress',
      'isAssigned',
      'isArchived',
    ],
    dateFields: ['dueDate'],
  },
  [SyncEntityType.TRAINER_NOTE]: {
    entityType: SyncEntityType.TRAINER_NOTE,
    priority: 2,
    prismaModel: 'trainerNote',
    allowedFields: ['trainerClientId', 'body', 'recordedAt', 'isArchived'],
    dateFields: ['recordedAt'],
  },
  [SyncEntityType.TRAINER_PROFILE]: {
    entityType: SyncEntityType.TRAINER_PROFILE,
    priority: 2,
    prismaModel: 'trainerProfile',
    allowedFields: [
      'businessName',
      'trainerName',
      'bio',
      'contactEmail',
      'instagram',
      'website',
      'avatarMediaId',
      'coverMediaId',
      'expertise',
      'qualifications',
      'services',
      'isArchived',
    ],
    dateFields: [],
  },

  // ── Priority 3 (Lower): Media Metadata ───────────────────────────────────
  [SyncEntityType.MEDIA]: {
    entityType: SyncEntityType.MEDIA,
    priority: 3,
    prismaModel: 'media',
    allowedFields: [
      'dogId',
      'title',
      'description',
      'mediaDate',
      'isFavourite',
      'isArchived',
    ],
    dateFields: ['mediaDate'],
  },
  [SyncEntityType.MEDIA_COLLECTION]: {
    entityType: SyncEntityType.MEDIA_COLLECTION,
    priority: 3,
    prismaModel: 'mediaCollection',
    allowedFields: ['dogId', 'name', 'isArchived'],
    dateFields: [],
  },
};

const NON_NULL_STRING_FIELDS = new Set<string>([
  'name',
  'breed',
  'ageLabel',
  'sex',
  'businessName',
  'trainerName',
  'bio',
  'contactEmail',
  'instagram',
  'website',
  'email',
  'phone',
  'title',
  'instructions',
  'description',
  'notes',
  'category',
  'icon',
  'colour',
  'area',
  'location',
  'organisation',
  'level',
  'result',
  'placement',
  'judge',
  'section',
]);

export function sanitizeSyncPayload(
  descriptor: SyncEntityDescriptor,
  rawPayload: Record<string, unknown> = {},
): Record<string, unknown> {
  const allowed = new Set(descriptor.allowedFields);
  const dateSet = new Set(descriptor.dateFields);
  const clean: Record<string, unknown> = {};

  for (const [key, value] of Object.entries(rawPayload)) {
    if (!allowed.has(key) || value === undefined) continue;
    if (value === null && NON_NULL_STRING_FIELDS.has(key)) {
      clean[key] = '';
    } else if (dateSet.has(key) && typeof value === 'string') {
      clean[key] = new Date(value);
    } else {
      clean[key] = value;
    }
  }
  return clean;
}

/**
 * Deterministic safe auto-merge check (Backend Part 3 p. 5 & Data Architecture p. 20).
 * Succeeds ONLY when `baseSnapshot` is supplied and every field mutated by the local client
 * is still equal to `baseSnapshot` on the server (meaning the other device edited completely disjoint fields).
 */
export function trySafeAutoMerge(
  serverRecord: Record<string, unknown>,
  localPatch: Record<string, unknown>,
  baseSnapshot?: Record<string, unknown>,
): Record<string, unknown> | null {
  if (!baseSnapshot || Object.keys(localPatch).length === 0) {
    return null;
  }

  const merged: Record<string, unknown> = {};
  for (const [field, localVal] of Object.entries(localPatch)) {
    const baseVal = baseSnapshot[field];
    const serverVal = serverRecord[field];

    // If client did not actually change this field from base, skip
    if (valuesEqual(localVal, baseVal)) continue;

    // If server already equals client's desired value, no conflict
    if (valuesEqual(serverVal, localVal)) continue;

    // If server also changed this same field away from base -> destructive conflict!
    if (!valuesEqual(serverVal, baseVal)) {
      return null;
    }

    merged[field] = localVal;
  }

  return merged;
}

function valuesEqual(a: unknown, b: unknown): boolean {
  if (a === b) return true;
  if (a instanceof Date && b instanceof Date) return a.getTime() === b.getTime();
  if (a instanceof Date && typeof b === 'string') {
    return a.getTime() === new Date(b).getTime();
  }
  if (typeof a === 'string' && b instanceof Date) {
    return new Date(a).getTime() === b.getTime();
  }
  return JSON.stringify(a ?? null) === JSON.stringify(b ?? null);
}

export function serializeForJson(record: Record<string, unknown>): Record<string, unknown> {
  return JSON.parse(
    JSON.stringify(record, (_key, val) =>
      typeof val === 'bigint' ? val.toString() : val,
    ),
  ) as Record<string, unknown>;
}
