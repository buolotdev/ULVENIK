import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsArray,
  IsBoolean,
  IsDateString,
  IsEmail,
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

export class UpsertTrainerProfileDto {
  @ApiPropertyOptional({ example: 'Ulvenik K9 Academy' })
  @IsString()
  @MaxLength(200)
  @IsOptional()
  businessName?: string;

  @ApiPropertyOptional({ example: 'Alex Morgan' })
  @IsString()
  @MaxLength(160)
  @IsOptional()
  trainerName?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(4000)
  @IsOptional()
  bio?: string;

  @ApiPropertyOptional()
  @IsEmail()
  @MaxLength(255)
  @IsOptional()
  contactEmail?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(255)
  @IsOptional()
  instagram?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(255)
  @IsOptional()
  website?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  avatarMediaId?: string | null;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  coverMediaId?: string | null;

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  expertise?: string[];

  @ApiPropertyOptional()
  @IsArray()
  @IsOptional()
  qualifications?: Record<string, string>[];

  @ApiPropertyOptional()
  @IsArray()
  @IsOptional()
  services?: Record<string, string>[];
}

export class CreateTrainerClientDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  linkedClientAccountId?: string;

  @ApiProperty({ example: 'Jordan Taylor' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional()
  @IsEmail()
  @MaxLength(255)
  @IsOptional()
  email?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  phone?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  clientSince?: string;

  @ApiPropertyOptional({ default: true })
  @IsBoolean()
  @IsOptional()
  isActive?: boolean;

  @ApiPropertyOptional({ default: false })
  @IsBoolean()
  @IsOptional()
  isPinned?: boolean;
}

export class UpdateTrainerClientDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  @IsOptional()
  name?: string;

  @ApiPropertyOptional()
  @IsEmail()
  @MaxLength(255)
  @IsOptional()
  email?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  phone?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isActive?: boolean;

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

export class LinkClientDogAccessDto {
  @ApiProperty({ description: 'Existing Dog UUID (never duplicates Dog rows)' })
  @IsUUID()
  dogId!: string;

  @ApiPropertyOptional({
    enum: ['Read Only', 'Training & Homework', 'Custom'],
    default: 'Read Only',
  })
  @IsIn(['Read Only', 'Training & Homework', 'Custom'])
  @IsOptional()
  preset = 'Read Only';

  @ApiPropertyOptional({ type: [String], example: ['view_training', 'assign_homework'] })
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  grants?: string[];
}

export class CreateHomeworkDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  trainerClientId!: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiProperty({ example: 'Loose-Lead Heel 5 mins/day' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  instructions?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dueDate?: string;

  @ApiPropertyOptional({ enum: ['Not started', 'In progress', 'Completed'], default: 'Not started' })
  @IsIn(['Not started', 'In progress', 'Completed'])
  @IsOptional()
  progress = 'Not started';

  @ApiPropertyOptional({ default: true })
  @IsBoolean()
  @IsOptional()
  isAssigned?: boolean;
}

export class UpdateHomeworkDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(5000)
  @IsOptional()
  instructions?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dueDate?: string | null;

  @ApiPropertyOptional({ enum: ['Not started', 'In progress', 'Completed'] })
  @IsIn(['Not started', 'In progress', 'Completed'])
  @IsOptional()
  progress?: string;

  @ApiPropertyOptional()
  @IsBoolean()
  @IsOptional()
  isAssigned?: boolean;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class CreateTrainerNoteDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiProperty()
  @IsUUID()
  trainerClientId!: string;

  @ApiProperty({ description: 'Strictly private trainer note (never shared with client)' })
  @IsString()
  @MinLength(1)
  @MaxLength(10000)
  body!: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  recordedAt?: string;
}

export class ListTrainerQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  trainerClientId?: string;
}
