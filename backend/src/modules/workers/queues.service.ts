import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Queue } from 'bullmq';
import {
  ResolvedRedisOptions,
  resolveRedisConnectionOptions,
} from '../../config/redis-config.util';

export const QUEUE_NAMES = {
  MEDIA_PROCESSING: 'ulvenik-media-processing',
  DATA_EXPORTS: 'ulvenik-data-exports',
  STATISTICS_REBUILD: 'ulvenik-statistics-rebuild',
  RETENTION_PURGE: 'ulvenik-retention-purge',
  NOTIFICATIONS: 'ulvenik-notifications',
} as const;

export interface PushNotificationJobData {
  ownerUserId: string;
  category: string;
  title: string;
  body: string;
  payload?: Record<string, unknown>;
}

export interface MediaProcessJobData {
  mediaId: string;
  ownerUserId: string;
  cloudStorageKey: string;
  mimeType: string;
}

export interface DataExportJobData {
  exportJobId: string;
  ownerUserId: string;
  /** Transient encryption password kept ONLY in job payload during execution; NEVER stored in DB or logs. */
  exportPassword?: string;
}

export interface StatsRebuildJobData {
  ownerUserId: string;
  dogId?: string;
}

@Injectable()
export class QueuesService implements OnModuleDestroy {
  private readonly logger = new Logger(QueuesService.name);
  private readonly queues = new Map<string, Queue>();
  private readonly redisConnection: ResolvedRedisOptions;

  constructor(private readonly config: ConfigService) {
    this.redisConnection = resolveRedisConnectionOptions(this.config);
  }

  getConnectionOptions() {
    return this.redisConnection;
  }

  async enqueueMediaProcessing(data: MediaProcessJobData): Promise<string | null> {
    return this.addSafe(QUEUE_NAMES.MEDIA_PROCESSING, 'process-media', data, {
      attempts: 5,
      backoff: { type: 'exponential', delay: 3000 },
      removeOnComplete: 500,
      removeOnFail: 1000,
    });
  }

  async enqueueDataExport(data: DataExportJobData): Promise<string | null> {
    return this.addSafe(QUEUE_NAMES.DATA_EXPORTS, 'generate-export', data, {
      attempts: 3,
      backoff: { type: 'exponential', delay: 5000 },
      removeOnComplete: true, // Immediately remove job payload from Redis after completion (never keep transient passwords)
      removeOnFail: true,
    });
  }

  async enqueueStatsRebuild(data: StatsRebuildJobData): Promise<string | null> {
    return this.addSafe(QUEUE_NAMES.STATISTICS_REBUILD, 'rebuild-stats', data, {
      attempts: 3,
      backoff: { type: 'exponential', delay: 2000 },
      removeOnComplete: 200,
    });
  }

  async enqueueRetentionPurge(): Promise<string | null> {
    return this.addSafe(
      QUEUE_NAMES.RETENTION_PURGE,
      'sweep-expired-deletions',
      { triggeredAt: new Date().toISOString() },
      { attempts: 2, removeOnComplete: 50 },
    );
  }

  async enqueuePushNotification(
    data: PushNotificationJobData,
  ): Promise<string | null> {
    return this.addSafe(QUEUE_NAMES.NOTIFICATIONS, 'send-push', data, {
      attempts: 3,
      backoff: { type: 'exponential', delay: 2000 },
      removeOnComplete: 200,
    });
  }

  /**
   * Registers repeatable BullMQ scheduler jobs for daily retention purges,
   * 5-minute health reminder dispatches, and Monday weekly training digests.
   */
  async ensureRepeatableSchedules(): Promise<void> {
    if (this.config.get<string>('NODE_ENV') === 'test') {
      return;
    }
    try {
      const retentionQueue = this.getOrCreateQueue(QUEUE_NAMES.RETENTION_PURGE);
      await retentionQueue.upsertJobScheduler(
        'daily-retention-purge',
        { pattern: '0 3 * * *' },
        { name: 'sweep-expired-deletions', data: {} },
      );

      const notifQueue = this.getOrCreateQueue(QUEUE_NAMES.NOTIFICATIONS);
      await notifQueue.upsertJobScheduler(
        'health-reminders-5m',
        { pattern: '*/5 * * * *' },
        { name: 'dispatch-health-reminders', data: {} },
      );
      await notifQueue.upsertJobScheduler(
        'weekly-digest-monday',
        { pattern: '0 9 * * 1' },
        { name: 'dispatch-weekly-digest', data: {} },
      );
    } catch (error) {
      this.logger.warn(
        `Failed to register BullMQ repeatable schedules: ${error instanceof Error ? error.message : 'unknown'}`,
      );
    }
  }

  private getOrCreateQueue(name: string): Queue {
    let q = this.queues.get(name);
    if (!q) {
      q = new Queue(name, { connection: this.redisConnection });
      this.queues.set(name, q);
    }
    return q;
  }

  private async addSafe(
    queueName: string,
    jobName: string,
    data: unknown,
    opts?: Record<string, unknown>,
  ): Promise<string | null> {
    if (this.config.get<string>('NODE_ENV') === 'test') {
      return `test-job-${Date.now()}`;
    }
    try {
      const queue = this.getOrCreateQueue(queueName);
      const job = await queue.add(jobName, data, opts);
      return job.id ?? null;
    } catch (error) {
      this.logger.warn(
        `Failed to enqueue job ${jobName} on ${queueName}: ${error instanceof Error ? error.message : 'unknown'}`,
      );
      return null;
    }
  }

  async onModuleDestroy() {
    await Promise.all(
      Array.from(this.queues.values()).map((q) =>
        q.close().catch(() => undefined),
      ),
    );
  }
}
