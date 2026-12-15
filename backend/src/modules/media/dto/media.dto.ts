import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { MediaFileType } from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  IsArray,
  IsBoolean,
  IsDateString,
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { BaseListQueryDto } from '../../../common/dto/filter-query.dto';

export class InitiateMediaUploadDto {
  @ApiPropertyOptional({ description: 'Optional client offline UUID' })
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ description: 'Optional originating session UUID for storage key grouping' })
  @IsUUID()
  @IsOptional()
  sessionId?: string;

  @ApiProperty({ example: 'recall_clip.mp4' })
  @IsString()
  @MinLength(1)
  @MaxLength(255)
  originalFileName!: string;

  @ApiProperty({ example: 'video/mp4' })
  @IsString()
  @MaxLength(120)
  mimeType!: string;

  @ApiProperty({ example: 12582912 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  fileSizeBytes!: number;

  @ApiPropertyOptional({ description: 'Client-computed SHA-256 hex digest' })
  @IsString()
  @Length(64, 64)
  @IsOptional()
  checksumSha256?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(3000)
  @IsOptional()
  description?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  mediaDate?: string;

  @ApiPropertyOptional({
    default: false,
    description: 'Marks attachment private to trainer (inherits private visibility)',
  })
  @IsBoolean()
  @IsOptional()
  isPrivateTrainerOnly?: boolean;

  @ApiPropertyOptional({
    default: false,
    description: 'Force resumable S3 multipart upload (auto-enabled above 5 MB)',
  })
  @IsBoolean()
  @IsOptional()
  multipart?: boolean;

  @ApiPropertyOptional({
    default: 5242880,
    description: 'Part size in bytes for multipart uploads (minimum 5 MB)',
  })
  @Type(() => Number)
  @IsInt()
  @Min(5 * 1024 * 1024)
  @Max(100 * 1024 * 1024)
  @IsOptional()
  partSizeBytes?: number;
}

export class CompletedUploadPartDto {
  @ApiProperty({ example: 1 })
  @IsInt()
  @Min(1)
  partNumber!: number;

  @ApiProperty({ example: '"9b2cf535f27731c974343645a3985328"' })
  @IsString()
  @MinLength(1)
  eTag!: string;
}

export class CompleteMediaUploadDto {
  @ApiPropertyOptional({ description: 'S3 UploadId for multipart uploads' })
  @IsString()
  @IsOptional()
  uploadId?: string;

  @ApiPropertyOptional({ type: [CompletedUploadPartDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => CompletedUploadPartDto)
  @IsOptional()
  parts?: CompletedUploadPartDto[];

  @ApiPropertyOptional({ description: 'SHA-256 hex digest for integrity verification' })
  @IsString()
  @Length(64, 64)
  @IsOptional()
  checksumSha256?: string;

  @ApiPropertyOptional({ description: 'Video duration in seconds' })
  @IsInt()
  @Min(0)
  @IsOptional()
  durationSeconds?: number;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  widthPx?: number;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  heightPx?: number;
}

export class UpdateMediaDto {
  @ApiPropertyOptional()
  @IsString()
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(3000)
  @IsOptional()
  description?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  mediaDate?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isFavourite?: boolean;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class AttachMediaLinkDto {
  @ApiProperty({
    example: 'session',
    description: 'session | health | competition | milestone | collection | trainer_note',
  })
  @IsString()
  @MaxLength(40)
  targetType!: string;

  @ApiProperty()
  @IsUUID()
  targetId!: string;

  @ApiPropertyOptional({ example: 'Training' })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  section?: string;
}

export class ListMediaQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ enum: MediaFileType })
  @IsEnum(MediaFileType)
  @IsOptional()
  fileType?: MediaFileType;

  @ApiPropertyOptional()
  @Transform(({ obj, key, value }) => {
    const raw = obj && key in obj ? obj[key] : value;
    return raw === 'true' || raw === true ? true : raw === 'false' || raw === false ? false : undefined;
  })
  @IsBoolean()
  @IsOptional()
  isFavourite?: boolean;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  collectionId?: string;
}

export class CreateMediaCollectionDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  dogId!: string;

  @ApiProperty({ example: 'Agility Runs 2026' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;
}

export class UpdateMediaCollectionDto {
  @ApiProperty()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}
