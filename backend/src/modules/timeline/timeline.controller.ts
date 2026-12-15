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
  CreateMilestoneDto,
  CreateSmartCollectionDto,
  ListSmartCollectionsQueryDto,
  ListTimelineQueryDto,
  ToggleTimelineFavouriteDto,
  UpdateMilestoneDto,
  UpdateSmartCollectionDto,
} from './dto/timeline.dto';
import { TimelineService } from './timeline.service';

@ApiTags('Timeline, Milestones & Smart Collections')
@ApiBearerAuth('access-token')
@Controller('timeline')
export class TimelineController {
  constructor(private readonly timelineService: TimelineService) {}

  @Get()
  @ApiOperation({ summary: 'List chronological timeline events with filters and pagination' })
  listEvents(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListTimelineQueryDto,
  ) {
    return this.timelineService.listEvents(user, query);
  }

  @Patch('events/:id/favourite')
  @ApiOperation({ summary: 'Favourite or unfavourite a timeline event' })
  toggleFavourite(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ToggleTimelineFavouriteDto,
  ) {
    return this.timelineService.toggleEventFavourite(user, id, dto);
  }

  @Patch('events/:id/archive')
  @ApiOperation({ summary: 'Archive or restore a timeline event' })
  toggleArchive(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.timelineService.toggleEventArchive(user, id, dto);
  }

  // ── Milestones ───────────────────────────────────────────────────────────

  @Get('milestones')
  @ApiOperation({ summary: 'List manual milestones' })
  listMilestones(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListTimelineQueryDto,
  ) {
    return this.timelineService.listMilestones(user, query);
  }

  @Post('milestones')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a manual milestone (auto-projects onto Timeline)' })
  createMilestone(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateMilestoneDto,
  ) {
    return this.timelineService.createMilestone(user, dto);
  }

  @Patch('milestones/:id')
  @ApiOperation({ summary: 'Update a manual milestone' })
  updateMilestone(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMilestoneDto,
  ) {
    return this.timelineService.updateMilestone(user, id, dto);
  }

  @Delete('milestones/:id')
  @ApiOperation({ summary: 'Soft-delete a manual milestone' })
  deleteMilestone(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.timelineService.deleteMilestone(user, id);
  }

  // ── Smart Collections ────────────────────────────────────────────────────

  @Get('smart-collections')
  @ApiOperation({ summary: 'List saved smart collections' })
  listSmartCollections(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSmartCollectionsQueryDto,
  ) {
    return this.timelineService.listSmartCollections(user, query);
  }

  @Post('smart-collections')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a smart collection filter rule' })
  createSmartCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateSmartCollectionDto,
  ) {
    return this.timelineService.createSmartCollection(user, dto);
  }

  @Patch('smart-collections/:id')
  @ApiOperation({ summary: 'Update a smart collection' })
  updateSmartCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateSmartCollectionDto,
  ) {
    return this.timelineService.updateSmartCollection(user, id, dto);
  }

  @Delete('smart-collections/:id')
  @ApiOperation({ summary: 'Soft-delete a smart collection' })
  deleteSmartCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.timelineService.deleteSmartCollection(user, id);
  }
}
