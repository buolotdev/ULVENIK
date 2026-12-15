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
  CreateSessionDto,
  ListSessionsQueryDto,
  UpdateSessionDto,
} from './dto/session.dto';
import { SessionsService } from './sessions.service';

@ApiTags('Sessions (Training, S&C, Sport)')
@ApiBearerAuth('access-token')
@Controller('sessions')
export class SessionsController {
  constructor(private readonly sessionsService: SessionsService) {}

  @Get()
  @ApiOperation({
    summary:
      'List sessions with pagination, date range, dog/type/skill/activity/equipment/tag filters, and sorting',
  })
  list(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSessionsQueryDto,
  ) {
    return this.sessionsService.list(user, query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get full session details including linked equipment, rewards, skills, activities, and tags' })
  getById(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.sessionsService.getById(user, id);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a training, S&C, or sport session' })
  create(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateSessionDto,
  ) {
    return this.sessionsService.create(user, dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a session with optimistic locking and normalized join tables' })
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateSessionDto,
  ) {
    return this.sessionsService.update(user, id, dto);
  }

  @Patch(':id/archive')
  @ApiOperation({ summary: 'Archive or restore a session' })
  toggleArchive(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.sessionsService.toggleArchive(user, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Soft-delete a session and its timeline projection' })
  softDelete(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.sessionsService.softDelete(user, id);
  }
}
