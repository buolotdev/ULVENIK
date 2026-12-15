import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import {
  ListConflictsQueryDto,
  ResolveConflictDto,
  SyncPullQueryDto,
  SyncPushDto,
} from './dto/sync.dto';
import { SyncService } from './sync.service';

@ApiTags('Offline-First Synchronisation Engine')
@ApiBearerAuth('access-token')
@Controller('sync')
export class SyncController {
  constructor(private readonly syncService: SyncService) {}

  @Post('push')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary:
      'Push batched offline mutations (priority-ordered, Operation ID idempotent, optimistic locking + auto-merge/conflict preservation)',
  })
  push(@CurrentUser() user: AuthenticatedUser, @Body() dto: SyncPushDto) {
    return this.syncService.push(user, dto);
  }

  @Get('pull')
  @ApiOperation({
    summary:
      'Pull incremental cloud delta changes since cursor (includes soft-delete tombstones, entitlements, and open conflict count)',
  })
  pull(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: SyncPullQueryDto,
  ) {
    return this.syncService.pull(user, query);
  }

  @Get('conflicts')
  @ApiOperation({
    summary:
      'List sync conflicts preserving both local and cloud snapshots for user resolution',
  })
  listConflicts(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListConflictsQueryDto,
  ) {
    return this.syncService.listConflicts(user, query);
  }

  @Post('conflicts/:id/resolve')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary:
      'Resolve a sync conflict using KEEP_LOCAL, KEEP_CLOUD, or MERGE_MANUAL',
  })
  resolveConflict(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResolveConflictDto,
  ) {
    return this.syncService.resolveConflict(user, id, dto);
  }

  @Get('status')
  @ApiOperation({
    summary:
      'Retrieve sync audit telemetry, last sync timestamp, open conflict count, and refreshed entitlements',
  })
  getStatus(@CurrentUser() user: AuthenticatedUser) {
    return this.syncService.getStatus(user);
  }
}
