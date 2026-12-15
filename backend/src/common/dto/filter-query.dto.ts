import { ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
} from 'class-validator';
import { PaginationQueryDto } from './pagination.dto';

export class BaseListQueryDto extends PaginationQueryDto {
  @ApiPropertyOptional({ description: 'Case-insensitive partial search term' })
  @IsString()
  @MaxLength(160)
  @IsOptional()
  search?: string;

  @ApiPropertyOptional({ default: false })
  @Transform(({ obj, key, value }) => {
    const raw = obj && key in obj ? obj[key] : value;
    return raw === 'true' || raw === true ? true : raw === 'false' || raw === false ? false : undefined;
  })
  @IsBoolean()
  @IsOptional()
  isArchived?: boolean;

  @ApiPropertyOptional({ enum: ['asc', 'desc'], default: 'desc' })
  @IsIn(['asc', 'desc'])
  @IsOptional()
  sortOrder: 'asc' | 'desc' = 'desc';
}

export class DateRangeListQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional({ description: 'Filter by Dog UUID' })
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ description: 'ISO-8601 start date inclusive' })
  @IsDateString()
  @IsOptional()
  dateFrom?: string;

  @ApiPropertyOptional({ description: 'ISO-8601 end date inclusive' })
  @IsDateString()
  @IsOptional()
  dateTo?: string;
}

export class ArchiveToggleDto {
  @ApiPropertyOptional({ default: true })
  @IsBoolean()
  isArchived!: boolean;

  @ApiPropertyOptional({ description: 'Optimistic lock version check' })
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}
