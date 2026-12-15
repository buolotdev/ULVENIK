import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { GoalStatus, GoalTrackingMode } from '@prisma/client';
import {
  IsArray,
  IsDateString,
  IsEnum,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { BaseListQueryDto } from '../../../common/dto/filter-query.dto';

export class CreateGoalDto {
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
  skillExerciseId?: string;

  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  scActivityId?: string;

  @ApiProperty({ example: '10 Distraction-Free Recalls' })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  title!: string;

  @ApiProperty({ example: 'Training', description: 'Training | S&C | Health | Sport' })
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  category!: string;

  @ApiPropertyOptional({ enum: GoalTrackingMode, default: GoalTrackingMode.MANUAL })
  @IsEnum(GoalTrackingMode)
  @IsOptional()
  trackingMode: GoalTrackingMode = GoalTrackingMode.MANUAL;

  @ApiPropertyOptional({ example: 'Sessions' })
  @IsString()
  @MaxLength(60)
  @IsOptional()
  targetUnit?: string;

  @ApiPropertyOptional({ example: 10 })
  @IsNumber()
  @IsOptional()
  targetValue?: number;

  @ApiPropertyOptional({ example: 0 })
  @IsNumber()
  @IsOptional()
  currentValue?: number;

  @ApiPropertyOptional({ example: 'High' })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  priority?: string;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dueDate?: string;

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

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  linkedRecordIds?: string[];
}

export class UpdateGoalDto {
  @ApiPropertyOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  @IsOptional()
  title?: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional({ enum: GoalTrackingMode })
  @IsEnum(GoalTrackingMode)
  @IsOptional()
  trackingMode?: GoalTrackingMode;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  targetUnit?: string | null;

  @ApiPropertyOptional()
  @IsNumber()
  @IsOptional()
  targetValue?: number | null;

  @ApiPropertyOptional()
  @IsNumber()
  @IsOptional()
  currentValue?: number;

  @ApiPropertyOptional({ enum: GoalStatus })
  @IsEnum(GoalStatus)
  @IsOptional()
  status?: GoalStatus;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(20)
  @IsOptional()
  priority?: string | null;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  dueDate?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(2000)
  @IsOptional()
  description?: string | null;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(4000)
  @IsOptional()
  notes?: string | null;

  @ApiPropertyOptional({ type: [String] })
  @IsArray()
  @IsString({ each: true })
  @IsOptional()
  linkedRecordIds?: string[];

  @ApiPropertyOptional()
  @IsInt()
  @Min(1)
  @IsOptional()
  expectedRecordVersion?: number;
}

export class ListGoalsQueryDto extends BaseListQueryDto {
  @ApiPropertyOptional()
  @IsUUID()
  @IsOptional()
  dogId?: string;

  @ApiPropertyOptional({ enum: GoalStatus })
  @IsEnum(GoalStatus)
  @IsOptional()
  status?: GoalStatus;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(60)
  @IsOptional()
  category?: string;

  @ApiPropertyOptional({ enum: ['dueDate', 'createdAt', 'updatedAt', 'title'], default: 'updatedAt' })
  @IsIn(['dueDate', 'createdAt', 'updatedAt', 'title'])
  @IsOptional()
  sortBy: 'dueDate' | 'createdAt' | 'updatedAt' | 'title' = 'updatedAt';
}
