import {
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Injectable,
  Module,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { GoalStatus, SessionType } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { PrismaService } from '../../database/prisma.service';
import { QueuesService } from '../workers/queues.service';

@Injectable()
export class StatisticsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly queues: QueuesService,
  ) {}

  /**
   * Computes derived summaries strictly from primary source records (Backend Part 2 p. 10).
   */
  async getSummary(user: AuthenticatedUser, dogId?: string) {
    const sessionWhere = {
      ownerUserId: user.userId,
      isDeleted: false,
      isDraft: false,
      ...(dogId ? { dogId } : {}),
    };

    const [
      dogCount,
      sessionAgg,
      byType,
      activeGoals,
      completedGoals,
      upcomingReminders,
    ] = await Promise.all([
      this.prisma.dog.count({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          isArchived: false,
        },
      }),
      this.prisma.session.aggregate({
        where: sessionWhere,
        _count: { id: true },
        _sum: { durationMinutes: true },
      }),
      this.prisma.session.groupBy({
        by: ['sessionType'],
        where: sessionWhere,
        _count: { id: true },
        _sum: { durationMinutes: true },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          status: GoalStatus.ACTIVE,
          ...(dogId ? { dogId } : {}),
        },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          status: GoalStatus.COMPLETED,
          ...(dogId ? { dogId } : {}),
        },
      }),
      this.prisma.healthReminder.count({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          isCompleted: false,
          dueAt: { gte: new Date() },
          ...(dogId ? { dogId } : {}),
        },
      }),
    ]);

    const breakdown: Record<
      string,
      { session_count: number; total_minutes: number }
    > = {
      [SessionType.TRAINING]: { session_count: 0, total_minutes: 0 },
      [SessionType.SC]: { session_count: 0, total_minutes: 0 },
      [SessionType.SPORT]: { session_count: 0, total_minutes: 0 },
    };

    for (const row of byType) {
      breakdown[row.sessionType] = {
        session_count: row._count.id,
        total_minutes: row._sum.durationMinutes ?? 0,
      };
    }

    return {
      scope: dogId ? { type: 'dog', dog_id: dogId } : { type: 'dashboard' },
      active_dogs: dogCount,
      total_sessions: sessionAgg._count.id,
      total_minutes: sessionAgg._sum.durationMinutes ?? 0,
      by_session_type: breakdown,
      goals: {
        active: activeGoals,
        completed: completedGoals,
      },
      upcoming_reminders: upcomingReminders,
      calculated_at: new Date().toISOString(),
    };
  }

  async triggerAsyncRebuild(user: AuthenticatedUser, dogId?: string) {
    const jobId = await this.queues.enqueueStatsRebuild({
      ownerUserId: user.userId,
      dogId,
    });
    return { queued: true, job_id: jobId };
  }
}

@ApiTags('Statistics (Derived Summaries)')
@ApiBearerAuth('access-token')
@Controller('statistics')
export class StatisticsController {
  constructor(private readonly statsService: StatisticsService) {}

  @Get('summary')
  @ApiOperation({
    summary:
      'Retrieve dashboard or per-dog derived statistics computed from authoritative sessions & goals',
  })
  @ApiQuery({ name: 'dogId', required: false })
  getSummary(
    @CurrentUser() user: AuthenticatedUser,
    @Query('dogId') dogId?: string,
  ) {
    return this.statsService.getSummary(user, dogId);
  }

  @Post('rebuild')
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({ summary: 'Enqueue an asynchronous statistics cache rebuild job' })
  rebuild(
    @CurrentUser() user: AuthenticatedUser,
    @Query('dogId') dogId?: string,
  ) {
    return this.statsService.triggerAsyncRebuild(user, dogId);
  }
}

@Module({
  controllers: [StatisticsController],
  providers: [StatisticsService],
  exports: [StatisticsService],
})
export class StatisticsModule {}
