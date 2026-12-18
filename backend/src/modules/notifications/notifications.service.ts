import { Injectable, NotFoundException, Optional } from '@nestjs/common';
import { GoalStatus, Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';
import { ListNotificationsQueryDto } from './dto/notification.dto';
import { PushService } from './push.service';

@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    @Optional() private readonly pushService?: PushService,
  ) {}

  async list(user: AuthenticatedUser, query: ListNotificationsQueryDto) {
    const where: Prisma.NotificationWhereInput = {
      ownerUserId: user.userId,
      ...(query.unreadOnly ? { readAt: null } : {}),
      ...(query.category ? { category: query.category } : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total, unreadCount] = await Promise.all([
      this.prisma.notification.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take: query.limit,
      }),
      this.prisma.notification.count({ where }),
      this.prisma.notification.count({
        where: { ownerUserId: user.userId, readAt: null },
      }),
    ]);

    return {
      ...buildPaginatedResult(items, total, query.page, query.limit),
      unread_count: unreadCount,
    };
  }

  async markRead(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.notification.findFirst({
      where: { id, ownerUserId: user.userId },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'NOTIFICATION_NOT_FOUND',
        message: 'Notification not found.',
      });
    }

    return this.prisma.notification.update({
      where: { id: existing.id },
      data: { readAt: existing.readAt ?? new Date() },
    });
  }

  async markAllRead(user: AuthenticatedUser) {
    const res = await this.prisma.notification.updateMany({
      where: { ownerUserId: user.userId, readAt: null },
      data: { readAt: new Date() },
    });
    return { marked_read: res.count };
  }

  /**
   * Finds due health reminders within the lookahead window that have not been notified yet
   * and delivers in-app + FCM push alerts once per (reminderId, dueAt) occurrence.
   */
  async dispatchDueHealthReminders(lookaheadMinutes = 15): Promise<number> {
    if (!this.pushService) return 0;

    const now = new Date();
    const horizon = new Date(now.getTime() + lookaheadMinutes * 60_000);
    const floor = new Date(now.getTime() - 24 * 60 * 60_000);

    const reminders = await this.prisma.healthReminder.findMany({
      where: {
        isDeleted: false,
        isArchived: false,
        isCompleted: false,
        dueAt: { gte: floor, lte: horizon },
        owner: { isDeleted: false },
      },
      include: {
        dog: { select: { name: true } },
      },
      take: 250,
    });

    let dispatched = 0;
    for (const reminder of reminders) {
      const reminderKey = `${reminder.id}:${reminder.dueAt.toISOString()}`;
      const existing = await this.prisma.notification.findFirst({
        where: {
          ownerUserId: reminder.ownerUserId,
          category: 'HEALTH_REMINDER',
          payload: {
            path: ['reminder_key'],
            equals: reminderKey,
          },
        },
        select: { id: true },
      });

      if (existing) continue;

      await this.pushService.sendToUser({
        ownerUserId: reminder.ownerUserId,
        category: 'HEALTH_REMINDER',
        title: `${reminder.dog?.name ? `${reminder.dog.name}: ` : ''}${reminder.title}`,
        body: `Health reminder (${reminder.category.toLowerCase()}) due ${reminder.dueAt.toISOString().slice(0, 10)}.`,
        scheduledFor: reminder.dueAt,
        payload: {
          reminder_id: reminder.id,
          reminder_key: reminderKey,
          dog_id: reminder.dogId,
        },
      });
      dispatched += 1;
    }

    return dispatched;
  }

  /**
   * Sends a weekly training & goal progress summary notification per active user
   * once per ISO week.
   */
  async dispatchWeeklyDigests(): Promise<number> {
    if (!this.pushService) return 0;

    const now = new Date();
    const weekAgo = new Date(now.getTime() - 7 * 24 * 60 * 60_000);
    const jan4 = new Date(Date.UTC(now.getUTCFullYear(), 0, 4));
    const weekNo = Math.ceil(
      ((now.getTime() - jan4.getTime()) / 86_400_000 + jan4.getUTCDay() + 1) / 7,
    );
    const weekKey = `${now.getUTCFullYear()}-W${String(weekNo).padStart(2, '0')}`;

    const accounts = await this.prisma.account.findMany({
      where: { isDeleted: false },
      select: { id: true, notificationPrefs: true },
      take: 500,
    });

    let sent = 0;
    for (const acc of accounts) {
      const prefs =
        typeof acc.notificationPrefs === 'object' && acc.notificationPrefs !== null
          ? (acc.notificationPrefs as Record<string, unknown>)
          : {};
      if (prefs.weekly_digest === false || prefs.weeklyDigest === false) {
        continue;
      }

      const alreadySent = await this.prisma.notification.findFirst({
        where: {
          ownerUserId: acc.id,
          category: 'WEEKLY_DIGEST',
          payload: { path: ['week_key'], equals: weekKey },
        },
        select: { id: true },
      });
      if (alreadySent) continue;

      const [sessionsAgg, completedGoals] = await Promise.all([
        this.prisma.session.aggregate({
          where: {
            ownerUserId: acc.id,
            isDeleted: false,
            isDraft: false,
            sessionDate: { gte: weekAgo },
          },
          _count: { id: true },
          _sum: { durationMinutes: true },
        }),
        this.prisma.goal.count({
          where: {
            ownerUserId: acc.id,
            isDeleted: false,
            status: GoalStatus.COMPLETED,
            updatedAt: { gte: weekAgo },
          },
        }),
      ]);

      if (sessionsAgg._count.id === 0 && completedGoals === 0) continue;

      const minutes = sessionsAgg._sum.durationMinutes ?? 0;
      await this.pushService.sendToUser({
        ownerUserId: acc.id,
        category: 'WEEKLY_DIGEST',
        title: 'Your Weekly ULVENIK Summary',
        body: `${sessionsAgg._count.id} training sessions (${minutes} mins) and ${completedGoals} completed goals this week.`,
        payload: {
          week_key: weekKey,
          session_count: sessionsAgg._count.id,
          total_minutes: minutes,
          completed_goals: completedGoals,
        },
      });
      sent += 1;
    }

    return sent;
  }
}
