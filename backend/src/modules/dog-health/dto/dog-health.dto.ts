import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { HealthRecordCategory, ReminderCategory } from '@prisma/client';
import {
  IsBoolean,
  IsDateString,
  IsEnum,
  IsIn,
  IsInt,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { DateRangeListQueryDto } from '../../../common/dto/filter-query.dto';

export class CreateHealthRecordDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  dogId!: string;

  @ApiProperty({ enum: HealthRecordCategory, example: HealthRecordCategory.WEIGHT })
  @IsEnum(HealthRecordCategory)
  category!: HealthRecordCategory;

  @ApiPropertyOptional({ example: 'Weight' })
  @IsString()
  @MaxLength(100)
  @IsOptional()
  area?: string;

  @ApiPropertyOptional({ example: 'Monthly Weight Check' })
  @IsString()
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiProperty({ example: '2026-12-01T10:00:00.000Z' })
  @IsDateString()
  recordedAt!: string;

  @ApiPropertyOptional({ example: '10:00' })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  recordedTimeLabel?: string;

  @ApiPropertyOptional({ example: 24.5, description: 'Numeric value for weight or BCS (1-9)' })
  @IsNumber()
  @IsOptional()
  numericValue?: number;

  @ApiPropertyOptional({ example: 'kg' })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  unit?: string;

  @ApiPropertyOptional({ description: 'Category-specific key/value fields' })
  @IsObject()
  @IsOptional()
  fields?: Record<string, unknown>;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  notes?: string;
}

export class UpdateHealthRecordDto {
  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  area?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  recordedAt?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(20)
  @IsOptional()
  recordedTimeLabel?: string | null;

  @ApiPropertyOptional()
  @IsNumber()
  @IsOptional()
  numericValue?: number | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(20)
  @IsOptional()
  unit?: string | null;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  fields?: Record<string, unknown>;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListHealthRecordsQueryDto extends DateRangeListQueryDto {
  @ApiPropertyOptional({ enum: HealthRecordCategory })
  @IsEnum(HealthRecordCategory)
  @IsOptional()
  category?: HealthRecordCategory;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  area?: string;

  @ApiPropertyOptional({ enum: ['recordedAt', 'createdAt', 'updatedAt'], default: 'recordedAt' })
  @IsIn(['recordedAt', 'createdAt', 'updatedAt'])
  @IsOptional()
  sortBy: 'recordedAt' | 'createdAt' | 'updatedAt' = 'recordedAt';
}

export class CreateHealthReminderDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  dogId!: string;

  @ApiProperty({ example: 'Annual Booster Vaccination' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title!: string;

  @ApiPropertyOptional({ enum: ReminderCategory, default: ReminderCategory.OTHER })
  @IsEnum(ReminderCategory)
  @IsOptional()
  category: ReminderCategory = ReminderCategory.OTHER;

  @ApiProperty({ example: '2026-12-15T09:30:00.000Z' })
  @IsDateString()
  dueAt!: string;

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  hasTime?: boolean;

  @ApiPropertyOptional({ default: 'None', example: 'Monthly' })
  @IsString()
  @MaxLength(60)
  @IsOptional()
  repeatRule?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  linkedRecordId?: string;

  @ApiPropertyOptional({ example: '1 day before' })
  @IsString()
  @MaxLength(60)
  @IsOptional()
  notifyOffset?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(3000)
  @IsOptional()
  notes?: string;
}

export class UpdateHealthReminderDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional({ enum: ReminderCategory })
  @IsEnum(ReminderCategory)
  @IsOptional()
  category?: ReminderCategory;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dueAt?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  hasTime?: boolean;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  repeatRule?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  notifyOffset?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(3000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isCompleted?: boolean;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListHealthRemindersQueryDto extends DateRangeListQueryDto {
  @ApiPropertyOptional({ enum: ['upcoming', 'overdue', 'completed', 'all'], default: 'all' })
  @IsIn(['upcoming', 'overdue', 'completed', 'all'])
  @IsOptional()
  bucket: 'upcoming' | 'overdue' | 'completed' | 'all' = 'all';

  @ApiPropertyOptional({ enum: ReminderCategory })
  @IsEnum(ReminderCategory)
  @IsOptional()
  category?: ReminderCategory;
}
