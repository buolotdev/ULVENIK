import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsDateString,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import {
  BaseListQueryDto,
  DateRangeListQueryDto,
} from '../../../common/dto/filter-query.dto';

export class ListTimelineQueryDto extends DateRangeListQueryDto {
  @ApiPropertyOptional({
    example: 'Training',
    description: 'Training | S&C | Health | Sport | Goals | Milestones',
  })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional()
  @Transform(({ obj, key, value }) => {
    const raw = obj && key in obj ? obj[key] : value;
    return raw === 'true' || raw === true ? true : raw === 'false' || raw === false ? false : undefined;
  })
  @IsBoolean()
  @IsOptional()
  isFavourite?: boolean;
}

export class ToggleTimelineFavouriteDto {
  @ApiProperty({ example: true })
  @IsBoolean()
  isFavourite!: boolean;
}

export class CreateMilestoneDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  dogId!: string;

  @ApiProperty({ example: 'First Off-Lead Park Walk' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title!: string;

  @ApiProperty({ example: '2026-12-01T14:00:00.000Z' })
  @IsDateString()
  milestoneDate!: string;

  @ApiPropertyOptional({ example: '14:00' })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  timeLabel?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  notes?: string;
}

export class UpdateMilestoneDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  milestoneDate?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(20)
  @IsOptional()
  timeLabel?: string | null;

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

export class CreateSmartCollectionDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty({ example: 'Long Training Sessions with Video' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional({ default: 'All Record Types' })
  @IsString()
  @MaxLength(60)
  @IsOptional()
  categoryFilter?: string;

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  mediaOnly?: boolean;

  @ApiPropertyOptional({ example: 30 })
  @IsInt()
  @Min(1)
  @IsOptional()
  minMinutes?: number;

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  isPinned?: boolean;
}

export class UpdateSmartCollectionDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  categoryFilter?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  mediaOnly?: boolean;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  minMinutes?: number | null;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isPinned?: boolean;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListSmartCollectionsQueryDto extends BaseListQueryDto {}
