import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Queue } from 'bullmq';

export const QUEUE_NAMES = {
  MEDIA_PROCESSING: 'ulvenik-media-processing',
  DATA_EXPORTS: 'ulvenik-data-exports',
  STATISTICS_REBUILD: 'ulvenik-statistics-rebuild',
  RETENTION_PURGE: 'ulvenik-retention-purge',
} as const;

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
  private readonly redisConnection: {
    host: string;
    port: number;
    password?: string;
    maxRetriesPerRequest: null;
  };

  constructor(private readonly config: ConfigService) {
    this.redisConnection = {
      host: this.config.get<string>('REDIS_HOST', 'localhost'),
      port: this.config.get<number>('REDIS_PORT', 6379),
      password: this.config.get<string>('REDIS_PASSWORD') || undefined,
      maxRetriesPerRequest: null,
    };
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
