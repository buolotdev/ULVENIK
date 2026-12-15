import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { LibraryItemKind } from '@prisma/client';
import {
  IsEnum,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { BaseListQueryDto } from '../../../common/dto/filter-query.dto';

export class CreateLibraryItemDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty({ enum: LibraryItemKind, example: LibraryItemKind.EQUIPMENT })
  @IsEnum(LibraryItemKind)
  kind!: LibraryItemKind;

  @ApiProperty({ example: 'Long Line 10m' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional({ example: 'Leash' })
  @IsString()
  @MaxLength(100)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional({ example: 'leash' })
  @IsString()
  @MaxLength(80)
  @IsOptional()
  icon?: string;

  @ApiPropertyOptional({ example: '#D4A843' })
  @IsString()
  @MaxLength(32)
  @IsOptional()
  colour?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  notes?: string;
}

export class UpdateLibraryItemDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(80)
  @IsOptional()
  icon?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(32)
  @IsOptional()
  colour?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  notes?: string;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListLibraryQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional({ enum: LibraryItemKind })
  @IsEnum(LibraryItemKind)
  @IsOptional()
  kind?: LibraryItemKind;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(100)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional({ enum: ['name', 'createdAt', 'updatedAt'], default: 'name' })
  @IsIn(['name', 'createdAt', 'updatedAt'])
  @IsOptional()
  sortBy: 'name' | 'createdAt' | 'updatedAt' = 'name';
}
