import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsDateString,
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
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';
import { BaseListQueryDto } from '../../../common/dto/filter-query.dto';

export class DogCoverCropDto {
  @ApiPropertyOptional({ default: 1 })
  @IsNumber()
  @IsOptional()
  scale = 1;

  @ApiPropertyOptional({ default: 0 })
  @IsNumber()
  @IsOptional()
  dx = 0;

  @ApiPropertyOptional({ default: 0 })
  @IsNumber()
  @IsOptional()
  dy = 0;
}

export class CreateDogDto {
  @ApiPropertyOptional({ description: 'Optional client-generated offline UUID' })
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty({ example: 'Murphy' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional({ example: 'Golden Retriever' })
  @IsString()
  @MaxLength(160)
  @IsOptional()
  breed?: string;

  @ApiPropertyOptional({ example: '2024-03-14' })
  @IsDateString()
  @IsOptional()
  dateOfBirth?: string;

  @ApiPropertyOptional({ example: '2 yrs' })
  @IsString()
  @MaxLength(60)
  @IsOptional()
  ageLabel?: string;

  @ApiPropertyOptional({ example: 'Male' })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  sex?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  heroMediaId?: string;

  @ApiPropertyOptional({ type: DogCoverCropDto })
  @ValidateNested()
  @Type(() => DogCoverCropDto)
  @IsOptional()
  coverCrop?: DogCoverCropDto;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  healthSummary?: Record<string, unknown>;

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  isClientDog?: boolean;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  externalOwnerName?: string;
}

export class UpdateDogDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  breed?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dateOfBirth?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  ageLabel?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(40)
  @IsOptional()
  sex?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  heroMediaId?: string | null;

  @ApiPropertyOptional({ type: DogCoverCropDto })
  @ValidateNested()
  @Type(() => DogCoverCropDto)
  @IsOptional()
  coverCrop?: DogCoverCropDto | null;

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  healthSummary?: Record<string, unknown> | null;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isClientDog?: boolean;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(160)
  @IsOptional()
  externalOwnerName?: string | null;

  @ApiPropertyOptional({ description: 'Optimistic lock check' })
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListDogsQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @Transform(({ obj, key, value }) => {
    const raw = obj && key in obj ? obj[key] : value;
    return raw === 'true' || raw === true ? true : raw === 'false' || raw === false ? false : undefined;
  })
  @IsBoolean()
  @IsOptional()
  isClientDog?: boolean;

  @ApiPropertyOptional({
    enum: ['name', 'createdAt', 'updatedAt', 'lastActiveAt'],
    default: 'updatedAt',
  })
  @IsIn(['name', 'createdAt', 'updatedAt', 'lastActiveAt'])
  @IsOptional()
  sortBy: 'name' | 'createdAt' | 'updatedAt' | 'lastActiveAt' = 'updatedAt';
}
