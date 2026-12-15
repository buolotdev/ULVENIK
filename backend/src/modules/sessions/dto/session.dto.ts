import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { SessionType } from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  IsArray,
  IsBoolean,
  IsDateString,
  IsEnum,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { DateRangeListQueryDto } from '../../../common/dto/filter-query.dto';

export class SessionActivityInputDto {
  @ApiProperty()
  @IsUUID()
  activityId!: string;

  @ApiPropertyOptional({
    description: 'Measured values map keyed by measure (reps, sets, duration, distance, weight)',
    example: { reps: { value: 10, unit: '' }, sets: { value: 3, unit: '' } },
  })
  @IsObject()
  @IsOptional()
  values?: Record<string, unknown>;
}

export class CreateSessionDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  dogId!: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  sportId?: string;

  @ApiProperty({ enum: SessionType, example: SessionType.TRAINING })
  @IsEnum(SessionType)
  sessionType!: SessionType;

  @ApiProperty({ example: 'Morning Recall & Focus' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name!: string;

  @ApiProperty({ example: '2026-12-01T09:00:00.000Z' })
  @IsDateString()
  sessionDate!: string;

  @ApiPropertyOptional({ example: 25 })
  @IsInt()
  @Min(0)
  @IsOptional()
  durationMinutes?: number;

  @ApiPropertyOptional({ description: 'Optional rating object' })
  @IsObject()
  @IsOptional()
  rating?: Record<string, unknown>;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(120)
  @IsOptional()
  weather?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  location?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(10000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional({
    description: 'Structured entries snapshot (e.g. per-sport attributed minutes)',
  })
  @IsArray()
  @IsOptional()
  structuredEntries?: Record<string, unknown>[];

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  isDraft?: boolean;

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  equipmentIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  rewardIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  skillIds?: string[];

  @ApiPropertyOptional({ type: [SessionActivityInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => SessionActivityInputDto)
  @IsOptional()
  activities?: SessionActivityInputDto[];

  @ApiPropertyOptional({ type: [String], example: ['park', 'distractions'] })
  @IsArray()
  @IsString({ each: true })
  @MaxLength(80, { each: true })
  @IsOptional()
  tags?: string[];
}

export class UpdateSessionDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  sportId?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  sessionDate?: string;

  @ApiPropertyOptional()
  @IsInt()
  @Min(0)
  @IsOptional()
  durationMinutes?: number | null;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  rating?: Record<string, unknown> | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(120)
  @IsOptional()
  weather?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  location?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(10000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsArray()
  @IsOptional()
  structuredEntries?: Record<string, unknown>[];

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isDraft?: boolean;

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  equipmentIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  rewardIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsUUID('all', { each: true })
  @IsOptional()
  skillIds?: string[];

  @ApiPropertyOptional({ type: [SessionActivityInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => SessionActivityInputDto)
  @IsOptional()
  activities?: SessionActivityInputDto[];

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsString({ each: true })
  @MaxLength(80, { each: true })
  @IsOptional()
  tags?: string[];

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListSessionsQueryDto extends DateRangeListQueryDto {
  @ApiPropertyOptional({ enum: SessionType })
  @IsEnum(SessionType)
  @IsOptional()
  sessionType?: SessionType;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  sportId?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  skillId?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  activityId?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  equipmentId?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(80)
  @IsOptional()
  tag?: string;

  @ApiPropertyOptional()
  @Transform(({ obj, key, value }) => {
    const raw = obj && key in obj ? obj[key] : value;
    return raw === 'true' || raw === true ? true : raw === 'false' || raw === false ? false : undefined;
  })
  @IsBoolean()
  @IsOptional()
  isDraft?: boolean;

  @ApiPropertyOptional({
    enum: ['sessionDate', 'name', 'durationMinutes', 'createdAt', 'updatedAt'],
    default: 'sessionDate',
  })
  @IsIn(['sessionDate', 'name', 'durationMinutes', 'createdAt', 'updatedAt'])
  @IsOptional()
  sortBy:
    | 'sessionDate'
    | 'name'
    | 'durationMinutes'
    | 'createdAt'
    | 'updatedAt' = 'sessionDate';
}
