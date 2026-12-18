import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Prisma } from '@prisma/client';
import {
  App,
  cert,
  getApps,
  initializeApp,
  ServiceAccount,
} from 'firebase-admin/app';
import { getMessaging, Messaging } from 'firebase-admin/messaging';
import { PrismaService } from '../../database/prisma.service';

export interface SendPushInput {
  ownerUserId: string;
  category: string;
  title: string;
  body: string;
  payload?: Record<string, unknown>;
  scheduledFor?: Date;
  skipPush?: boolean;
}

@Injectable()
export class PushService {
  private readonly logger = new Logger(PushService.name);
  private firebaseApp: App | null = null;
  private initAttempted = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {}

  isConfigured(): boolean {
    const raw = (this.config.get<string>('FIREBASE_SERVICE_ACCOUNT_JSON') ?? '').trim();
    return Boolean(raw);
  }

  private getMessagingClient(): Messaging | null {
    if (!this.firebaseApp && !this.initAttempted) {
      this.initAttempted = true;
      const raw = (this.config.get<string>('FIREBASE_SERVICE_ACCOUNT_JSON') ?? '').trim();
      if (!raw) return null;

      try {
        const parsed = JSON.parse(raw) as ServiceAccount & { private_key?: string };
        if (parsed.private_key && typeof parsed.private_key === 'string') {
          parsed.private_key = parsed.private_key.replace(/\\n/g, '\n');
        }
        const appName = 'ulvenik-fcm';
        const existing = getApps().find((a) => a.name === appName);
        this.firebaseApp =
          existing ??
          initializeApp({ credential: cert(parsed) }, appName);
      } catch (error) {
        this.logger.error(
          `Failed to initialize Firebase Admin SDK: ${error instanceof Error ? error.message : 'unknown error'}`,
        );
        return null;
      }
    }

    return this.firebaseApp ? getMessaging(this.firebaseApp) : null;
  }

  private shouldSendPush(prefs: Record<string, unknown> | null, category: string): boolean {
    if (!prefs || typeof prefs !== 'object') return true;
    if (prefs.push_enabled === false || prefs.pushEnabled === false) return false;

    const categoryMap =
      typeof prefs.categories === 'object' && prefs.categories !== null
        ? (prefs.categories as Record<string, unknown>)
        : prefs;
    const normalized = category.toLowerCase();
    if (categoryMap[category] === false || categoryMap[normalized] === false) {
      return false;
    }

    const qStart = typeof prefs.quiet_hours_start === 'string' ? prefs.quiet_hours_start : null;
    const qEnd = typeof prefs.quiet_hours_end === 'string' ? prefs.quiet_hours_end : null;
    if (qStart && qEnd && /^\d{2}:\d{2}$/.test(qStart) && /^\d{2}:\d{2}$/.test(qEnd)) {
      const now = new Date();
      const nowMins = now.getUTCHours() * 60 + now.getUTCMinutes();
      const [sh, sm] = qStart.split(':').map(Number);
      const [eh, em] = qEnd.split(':').map(Number);
      const startMins = sh * 60 + sm;
      const endMins = eh * 60 + em;
      if (startMins < endMins && nowMins >= startMins && nowMins < endMins) {
        return false;
      }
      if (startMins > endMins && (nowMins >= startMins || nowMins < endMins)) {
        return false;
      }
    }

    return true;
  }

  async sendToUser(input: SendPushInput) {
    const account = await this.prisma.account.findFirst({
      where: { id: input.ownerUserId, isDeleted: false },
      select: { id: true, notificationPrefs: true },
    });
    if (!account) return null;

    const notification = await this.prisma.notification.create({
      data: {
        ownerUserId: input.ownerUserId,
        category: input.category,
        title: input.title,
        body: input.body,
        payload: (input.payload ?? {}) as Prisma.InputJsonValue,
        scheduledFor: input.scheduledFor ?? null,
        deliveryState: 'PENDING',
      },
    });

    const prefs =
      typeof account.notificationPrefs === 'object' && account.notificationPrefs !== null
        ? (account.notificationPrefs as Record<string, unknown>)
        : null;

    if (input.skipPush || !this.shouldSendPush(prefs, input.category)) {
      return this.prisma.notification.update({
        where: { id: notification.id },
        data: { deliveryState: 'INBOX_ONLY' },
      });
    }

    const devices = await this.prisma.trustedDevice.findMany({
      where: {
        userId: input.ownerUserId,
        isRevoked: false,
        revokedAt: null,
        pushToken: { not: null },
      },
      select: { id: true, pushToken: true },
    });

    const validDevices = devices
      .filter(
        (d): d is { id: string; pushToken: string } =>
          typeof d.pushToken === 'string' && d.pushToken.trim().length > 0,
      );

    if (validDevices.length === 0) {
      return this.prisma.notification.update({
        where: { id: notification.id },
        data: { deliveryState: 'INBOX_ONLY' },
      });
    }

    const messaging = this.getMessagingClient();
    if (!messaging) {
      return this.prisma.notification.update({
        where: { id: notification.id },
        data: { deliveryState: 'INBOX_ONLY' },
      });
    }

    const stringData: Record<string, string> = {
      notification_id: notification.id,
      category: input.category,
    };
    if (input.payload) {
      for (const [k, v] of Object.entries(input.payload)) {
        if (v !== undefined && v !== null) {
          stringData[k] = typeof v === 'string' ? v : JSON.stringify(v);
        }
      }
    }

    let deliveredCount = 0;
    let failedCount = 0;
    const staleDeviceIds: string[] = [];

    for (let i = 0; i < validDevices.length; i += 500) {
      const chunk = validDevices.slice(i, i + 500);
      try {
        const res = await messaging.sendEachForMulticast({
          tokens: chunk.map((d) => d.pushToken),
          notification: {
            title: input.title,
            body: input.body,
          },
          data: stringData,
          apns: {
            payload: {
              aps: { sound: 'default' },
            },
          },
          android: {
            priority: 'high',
          },
        });

        deliveredCount += res.successCount;
        failedCount += res.failureCount;
        res.responses.forEach((resp, idx) => {
          const code = resp.error?.code;
          if (
            code === 'messaging/registration-token-not-registered' ||
            code === 'messaging/invalid-registration-token'
          ) {
            staleDeviceIds.push(chunk[idx].id);
          }
        });
      } catch (error) {
        failedCount += chunk.length;
        this.logger.warn(
          `FCM multicast batch failed for user ${input.ownerUserId}: ${error instanceof Error ? error.message : 'unknown'}`,
        );
      }
    }

    if (staleDeviceIds.length > 0) {
      await this.prisma.trustedDevice.updateMany({
        where: { id: { in: staleDeviceIds } },
        data: { pushToken: null },
      });
    }

    const finalState =
      deliveredCount > 0
        ? 'DELIVERED'
        : failedCount > 0
          ? 'FAILED'
          : 'INBOX_ONLY';

    return this.prisma.notification.update({
      where: { id: notification.id },
      data: {
        deliveryState: finalState,
        deliveredAt: deliveredCount > 0 ? new Date() : null,
      },
    });
  }
}
