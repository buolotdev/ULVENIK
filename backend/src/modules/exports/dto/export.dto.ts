import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ExportFormat, ExportMediaQuality } from '@prisma/client';
import {
  ArrayMinSize,
  IsArray,
  IsDateString,
  IsEnum,
  IsIn,
  IsOptional,
  IsString,
  Length,
} from 'class-validator';

/**
 * All 25 user-selectable categories from `Export my data.pdf` (Backend Guide Section 8.2).
 */
export const EXPORT_CATEGORIES = [
  'account',
  'dog_profiles',
  'training',
  'sc',
  'timeline',
  'goals',
  'stats',
  'health',
  'medications',
  'vaccinations',
  'allergies',
  'injuries',
  'weight',
  'vet',
  'competitions',
  'trainer_data',
  'photos',
  'videos',
  'documents',
  'notes',
  'equipment',
  'rewards',
  'custom_skills',
  'custom_exercises',
  'calendar_reminders',
] as const;

export type ExportCategory = (typeof EXPORT_CATEGORIES)[number];

export class CreateExportJobDto {
  @ApiProperty({ enum: ExportFormat, example: ExportFormat.ZIP })
  @IsEnum(ExportFormat)
  format!: ExportFormat;

  @ApiProperty({
    enum: EXPORT_CATEGORIES,
    isArray: true,
    example: ['account', 'dog_profiles', 'training', 'health', 'goals'],
  })
  @IsArray()
  @ArrayMinSize(1)
  @IsIn(EXPORT_CATEGORIES, { each: true })
  categories!: ExportCategory[];

  @ApiPropertyOptional({ description: 'Optional ISO-8601 start date filter' })
  @IsDateString()
  @IsOptional()
  dateFrom?: string;

  @ApiPropertyOptional({ description: 'Optional ISO-8601 end date filter' })
  @IsDateString()
  @IsOptional()
  dateTo?: string;

  @ApiPropertyOptional({
    enum: ExportMediaQuality,
    default: ExportMediaQuality.OPTIMISED,
  })
  @IsEnum(ExportMediaQuality)
  @IsOptional()
  mediaQuality: ExportMediaQuality = ExportMediaQuality.OPTIMISED;

  @ApiPropertyOptional({
    minLength: 8,
    maxLength: 128,
    description:
      'Optional one-time AES-256 encryption password. Used only during archive generation and NEVER stored on backend servers.',
  })
  @IsString()
  @Length(8, 128)
  @IsOptional()
  exportPassword?: string;
}
