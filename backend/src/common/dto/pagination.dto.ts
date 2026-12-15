import { ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, Max, Min } from 'class-validator';

/**
 * Standard pagination query parameters (Backend Part 5 p. 12).
 */
export class PaginationQueryDto {
  @ApiPropertyOptional({ type: Number, default: 1, minimum: 1 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @IsOptional()
  page: number = 1;

  @ApiPropertyOptional({ type: Number, default: 25, minimum: 1, maximum: 100 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  @IsOptional()
  limit: number = 25;
}

export interface PaginationMeta {
  current_page: number;
  total_pages: number;
  total_records: number;
  records_per_page: number;
  has_next_page: boolean;
}

export interface PaginatedResult<T> {
  items: T[];
  pagination: PaginationMeta;
}

export function buildPaginatedResult<T>(
  items: T[],
  totalRecords: number,
  page: number,
  limit: number,
): PaginatedResult<T> {
  const totalPages = Math.max(1, Math.ceil(totalRecords / limit));
  return {
    items,
    pagination: {
      current_page: page,
      total_pages: totalPages,
      total_records: totalRecords,
      records_per_page: limit,
      has_next_page: page < totalPages,
    },
  };
}
