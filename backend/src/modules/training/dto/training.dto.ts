import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { SkillExerciseKind } from '@prisma/client';
import {
  IsArray,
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
import { BaseListQueryDto } from '../../../common/dto/filter-query.dto';

export class CreateSkillExerciseDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiPropertyOptional({ description: 'Optional owning dog UUID' })
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiProperty({ enum: SkillExerciseKind, default: SkillExerciseKind.SKILL })
  @IsEnum(SkillExerciseKind)
  @IsOptional()
  kind: SkillExerciseKind = SkillExerciseKind.SKILL;

  @ApiProperty({ example: 'Recall under distraction' })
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
}

export class UpdateSkillExerciseDto {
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
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListSkillsQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ enum: SkillExerciseKind })
  @IsEnum(SkillExerciseKind)
  @IsOptional()
  kind?: SkillExerciseKind;

  @ApiPropertyOptional({ enum: ['name', 'createdAt', 'updatedAt'], default: 'name' })
  @IsIn(['name', 'createdAt', 'updatedAt'])
  @IsOptional()
  sortBy: 'name' | 'createdAt' | 'updatedAt' = 'name';
}

export class CreateScActivityDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  id?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiProperty({ example: 'Cavaletti Poles' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  description?: string;

  @ApiPropertyOptional({
    example: ['reps', 'sets', 'duration'],
    description: 'Measurement modes: reps, sets, duration, distance, weight',
  })
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  measures?: string[];

  @ApiPropertyOptional({
    example: { duration: 'sec', distance: 'm', weight: 'kg' },
  })
  @IsObject()
  @IsOptional()
  measureUnits?: Record<string, string>;
}

export class UpdateScActivityDto {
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
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  measures?: string[];

  @ApiPropertyOptional()
  @IsObject()
  @IsOptional()
  measureUnits?: Record<string, string>;

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListScActivitiesQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ enum: ['name', 'createdAt', 'updatedAt'], default: 'name' })
  @IsIn(['name', 'createdAt', 'updatedAt'])
  @IsOptional()
  sortBy: 'name' | 'createdAt' | 'updatedAt' = 'name';
}
