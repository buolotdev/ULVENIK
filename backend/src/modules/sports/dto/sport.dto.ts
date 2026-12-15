import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { CompetitionStatus } from '@prisma/client';
import {
  IsArray,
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
} from 'class-validator';
import { DateRangeListQueryDto } from '../../../common/dto/filter-query.dto';

export class CreateSportDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty({ example: 'Agility' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  description?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(4000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  settings?: Record<string, unknown>;
}

export class UpdateSportDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  description?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(4000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  settings?: Record<string, unknown>;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class CreateCompetitionDto {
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

  @ApiProperty({ example: 'Regional Spring Agility Trial' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name!: string;

  @ApiProperty({ example: '2026-12-20T09:00:00.000Z' })
  @IsDateString()
  competitionDate!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  location?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  organisation?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  level?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  result?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(80)
  @IsOptional()
  placement?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  judge?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsArray()
  @IsOptional()
  customResults?: Array<{ label: string; value: string }>;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  reminderOffset?: string;

  @ApiPropertyOptional({ enum: CompetitionStatus, default: CompetitionStatus.UPCOMING })
  @IsEnum(CompetitionStatus)
  @IsOptional()
  status: CompetitionStatus = CompetitionStatus.UPCOMING;
}

export class UpdateCompetitionDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  competitionDate?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  location?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  organisation?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  level?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  result?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(80)
  @IsOptional()
  placement?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  judge?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsArray()
  @IsOptional()
  customResults?: Array<{ label: string; value: string }>;

  @ApiPropertyOptional({ enum: CompetitionStatus })
  @IsEnum(CompetitionStatus)
  @IsOptional()
  status?: CompetitionStatus;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class CreateCompetitionAwardDto {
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
  competitionId?: string;

  @ApiProperty({ enum: ['QUALIFICATION', 'TITLE', 'AWARD'] })
  @IsIn(['QUALIFICATION', 'TITLE', 'AWARD'])
  awardKind!: 'QUALIFICATION' | 'TITLE' | 'AWARD';

  @ApiProperty({ example: 'Agility Grade 3 Clear Round' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  organisation?: string;

  @ApiProperty()
  @IsDateString()
  awardedAt!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(3000)
  @IsOptional()
  notes?: string;
}

export class ListSportsQueryDto extends DateRangeListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  sportId?: string;

  @ApiPropertyOptional({ enum: CompetitionStatus })
  @IsEnum(CompetitionStatus)
  @IsOptional()
  status?: CompetitionStatus;
}
