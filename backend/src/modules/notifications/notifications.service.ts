import { Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';
import { ListNotificationsQueryDto } from './dto/notification.dto';

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService) {}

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
}
