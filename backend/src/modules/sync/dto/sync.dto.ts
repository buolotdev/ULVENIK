import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ConflictStatus } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsDateString,
  IsEnum,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  Min,
  ValidateNested,
} from 'class-validator';
import { PaginationQueryDto } from '../../../common/dto/pagination.dto';

export enum SyncEntityType {
  // Priority 1 (Highest)
  DOG = 'dog',
  SESSION = 'session',
  HEALTH_RECORD = 'health_record',
  HEALTH_REMINDER = 'health_reminder',
  GOAL = 'goal',
  // Priority 2 (Medium)
  TIMELINE_EVENT = 'timeline_event',
  MILESTONE = 'milestone',
  SMART_COLLECTION = 'smart_collection',
  LIBRARY_ITEM = 'library_item',
  SKILL_EXERCISE = 'skill_exercise',
  SC_ACTIVITY = 'sc_activity',
  SPORT = 'sport',
  COMPETITION = 'competition',
  COMPETITION_AWARD = 'competition_award',
  TRAINER_CLIENT = 'trainer_client',
  HOMEWORK = 'homework',
  TRAINER_NOTE = 'trainer_note',
  TRAINER_PROFILE = 'trainer_profile',
  // Priority 3 (Lower)
  MEDIA = 'media',
  MEDIA_COLLECTION = 'media_collection',
}

export enum SyncActionType {
  CREATE = 'CREATE',
  UPDATE = 'UPDATE',
  ARCHIVE = 'ARCHIVE',
  DELETE = 'DELETE',
}

export enum ConflictResolutionStrategy {
  KEEP_LOCAL = 'KEEP_LOCAL',
  KEEP_CLOUD = 'KEEP_CLOUD',
  MERGE_MANUAL = 'MERGE_MANUAL',
}

export class SyncOperationInputDto {
  @ApiProperty({ description: 'Client-generated UUID for strict idempotency deduplication' })
  @IsUUID()
  operationId!: string;

  @ApiProperty({ enum: SyncEntityType })
  @IsEnum(SyncEntityType)
  entityType!: SyncEntityType;

  @ApiProperty({ description: 'Stable UUID of the target record' })
  @IsUUID()
  recordId!: string;

  @ApiProperty({ enum: SyncActionType })
  @IsEnum(SyncActionType)
  actionType!: SyncActionType;

  @ApiProperty({ description: 'Record version known by client before this mutation (0 for CREATE)' })
  @IsInt()
  @Min(0)
  baseVersion!: number;

  @ApiProperty({ description: 'UTC ISO-8601 timestamp when mutation was queued offline' })
  @IsDateString()
  clientTimestamp!: string;

  @ApiPropertyOptional({ description: 'Mutated fields for CREATE/UPDATE/ARCHIVE' })
  @IsObject()
  @IsOptional()
  payload?: Record<string, unknown>;

  @ApiPropertyOptional({
    description:
      'Optional pre-edit snapshot of fields changed by this device (enables safe deterministic auto-merge when server fields do not overlap)',
  })
  @IsObject()
  @IsOptional()
  baseSnapshot?: Record<string, unknown>;
}

export class SyncPushDto {
  @ApiProperty({ type: [SyncOperationInputDto] })
  @IsArray()
  @ArrayMaxSize(200)
  @ValidateNested({ each: true })
  @Type(() => SyncOperationInputDto)
  operations!: SyncOperationInputDto[];

  @ApiPropertyOptional({ default: 0, description: 'Client retry count for telemetry' })
  @IsInt()
  @Min(0)
  @IsOptional()
  retryCount?: number;
}

export class SyncPullQueryDto {
  @ApiPropertyOptional({
    description:
      'UTC ISO-8601 timestamp OR composite keyset cursor (<iso>|<entity_type>|<id> or <iso>|<id>) returned by previous pull',
  })
  @Matches(
    /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z(?:\|[a-z0-9_:-]+(?:\|[0-9a-fA-F-]+)?)?$/,
    {
      message:
        'cursor must be a UTC ISO-8601 timestamp or composite keyset cursor',
    },
  )
  @IsOptional()
  cursor?: string;

  @ApiPropertyOptional({ default: 200, minimum: 1, maximum: 500 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(500)
  @IsOptional()
  limit = 200;

  @ApiPropertyOptional({
    description: 'Optional comma-separated subset of entity types to pull',
    example: 'dog,session,health_record,goal',
  })
  @IsString()
  @IsOptional()
  entities?: string;
}

export class ListConflictsQueryDto extends PaginationQueryDto {
  @ApiPropertyOptional({ enum: ConflictStatus, default: ConflictStatus.OPEN })
  @IsEnum(ConflictStatus)
  @IsOptional()
  status?: ConflictStatus;
}

export class ResolveConflictDto {
  @ApiProperty({ enum: ConflictResolutionStrategy })
  @IsEnum(ConflictResolutionStrategy)
  strategy!: ConflictResolutionStrategy;

  @ApiPropertyOptional({
    description: 'Required when strategy is MERGE_MANUAL',
  })
  @IsObject()
  @IsOptional()
  mergedPayload?: Record<string, unknown>;
}
