import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import {
  CreateScActivityDto,
  CreateSkillExerciseDto,
  ListScActivitiesQueryDto,
  ListSkillsQueryDto,
  UpdateScActivityDto,
  UpdateSkillExerciseDto,
} from './dto/training.dto';
import { TrainingService } from './training.service';

@ApiTags('Training Skills & S&C Activities')
@ApiBearerAuth('access-token')
@Controller('training')
export class TrainingController {
  constructor(private readonly trainingService: TrainingService) {}

  @Get('skills')
  @ApiOperation({ summary: 'List user-created skills and exercises' })
  listSkills(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSkillsQueryDto,
  ) {
    return this.trainingService.listSkills(user, query);
  }

  @Get('skills/:id')
  @ApiOperation({ summary: 'Get a single skill or exercise' })
  getSkill(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainingService.getSkill(user, id);
  }

  @Post('skills')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a custom skill or exercise' })
  createSkill(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateSkillExerciseDto,
  ) {
    return this.trainingService.createSkill(user, dto);
  }

  @Patch('skills/:id')
  @ApiOperation({ summary: 'Update a skill or exercise' })
  updateSkill(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateSkillExerciseDto,
  ) {
    return this.trainingService.updateSkill(user, id, dto);
  }

  @Patch('skills/:id/archive')
  @ApiOperation({ summary: 'Archive or restore a skill or exercise' })
  archiveSkill(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.trainingService.archiveSkill(user, id, dto);
  }

  @Delete('skills/:id')
  @ApiOperation({ summary: 'Soft-delete a skill or exercise (preserves past sessions)' })
  deleteSkill(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainingService.deleteSkill(user, id);
  }

  // ── Strength & Conditioning Activities ───────────────────────────────────

  @Get('sc-activities')
  @ApiOperation({ summary: 'List user-created Strength & Conditioning activities' })
  listScActivities(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListScActivitiesQueryDto,
  ) {
    return this.trainingService.listScActivities(user, query);
  }

  @Get('sc-activities/:id')
  @ApiOperation({ summary: 'Get a single S&C activity' })
  getScActivity(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainingService.getScActivity(user, id);
  }

  @Post('sc-activities')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a custom S&C activity' })
  createScActivity(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateScActivityDto,
  ) {
    return this.trainingService.createScActivity(user, dto);
  }

  @Patch('sc-activities/:id')
  @ApiOperation({ summary: 'Update an S&C activity' })
  updateScActivity(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateScActivityDto,
  ) {
    return this.trainingService.updateScActivity(user, id, dto);
  }

  @Patch('sc-activities/:id/archive')
  @ApiOperation({ summary: 'Archive or restore an S&C activity' })
  archiveScActivity(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.trainingService.archiveScActivity(user, id, dto);
  }

  @Delete('sc-activities/:id')
  @ApiOperation({ summary: 'Soft-delete an S&C activity (preserves historical sessions)' })
  deleteScActivity(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainingService.deleteScActivity(user, id);
  }
}
