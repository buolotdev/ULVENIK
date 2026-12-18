import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  HeadBucketCommand,
  ListObjectsV2Command,
  S3Client,
} from '@aws-sdk/client-s3';
import Redis from 'ioredis';
import { resolveRedisConnectionOptions } from '../../config/redis-config.util';
import { PrismaService } from '../../database/prisma.service';

export type SubsystemState = 'up' | 'down' | 'degraded';

export interface ReadinessReport {
  status: 'ready' | 'degraded';
  environment: string;
  uptime_seconds: number;
  checks: {
    database: SubsystemState;
    redis: SubsystemState;
    object_storage: SubsystemState;
    auth_service: SubsystemState;
    sync_service: SubsystemState;
    worker_queue: SubsystemState;
  };
}

@Injectable()
export class HealthService {
  private readonly startedAt = Date.now();
  private readonly s3Client: S3Client | null;
  private readonly bucket: string;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {
    this.bucket = this.config.get<string>('S3_BUCKET', 'ulvenik-private-media');
    const accessKey = this.config.get<string>('S3_ACCESS_KEY', '').trim();
    const secretKey = this.config.get<string>('S3_SECRET_KEY', '').trim();
    const rawEndpoint = this.config.get<string>('S3_ENDPOINT', '').trim();
    const endpoint =
      rawEndpoint ||
      (this.config.get<string>('NODE_ENV') === 'development'
        ? 'http://localhost:9000'
        : '');

    this.s3Client =
      accessKey && secretKey && this.bucket
        ? new S3Client({
            region: this.config.get<string>('S3_REGION', 'eu-west-2') || 'auto',
            ...(endpoint ? { endpoint } : {}),
            forcePathStyle:
              this.config.get<string>('S3_FORCE_PATH_STYLE', 'true') === 'true',
            requestChecksumCalculation: 'WHEN_REQUIRED',
            responseChecksumValidation: 'WHEN_REQUIRED',
            credentials: {
              accessKeyId: accessKey,
              secretAccessKey: secretKey,
            },
          })
        : null;
  }

  getLiveness() {
    return {
      status: 'alive',
      service: this.config.get<string>('APP_NAME', 'ULVENIK API'),
      uptime_seconds: Math.floor((Date.now() - this.startedAt) / 1000),
    };
  }

  async getReadiness(): Promise<ReadinessReport> {
    const [dbOk, redisOk, s3Ok] = await Promise.all([
      this.prisma.isHealthy(),
      this.probeRedis(),
      this.probeS3(),
    ]);

    const allHealthy = dbOk && redisOk && s3Ok;

    return {
      status: allHealthy ? 'ready' : 'degraded',
      environment: this.config.get<string>('NODE_ENV', 'development'),
      uptime_seconds: Math.floor((Date.now() - this.startedAt) / 1000),
      checks: {
        database: dbOk ? 'up' : 'down',
        redis: redisOk ? 'up' : 'down',
        object_storage: s3Ok ? 'up' : 'down',
        auth_service: dbOk ? 'up' : 'degraded',
        sync_service: dbOk && redisOk ? 'up' : 'degraded',
        worker_queue: redisOk ? 'up' : 'down',
      },
    };
  }

  private async probeRedis(): Promise<boolean> {
    const conn = resolveRedisConnectionOptions(this.config);
    const client = new Redis({
      host: conn.host,
      port: conn.port,
      username: conn.username,
      password: conn.password,
      db: conn.db,
      tls: conn.tls,
      connectTimeout: 1500,
      maxRetriesPerRequest: 1,
      lazyConnect: true,
    });

    try {
      await client.connect();
      const pong = await client.ping();
      return pong === 'PONG';
    } catch {
      return false;
    } finally {
      client.disconnect();
    }
  }

  private async probeS3(): Promise<boolean> {
    if (!this.s3Client) return false;
    try {
      await this.s3Client.send(
        new HeadBucketCommand({ Bucket: this.bucket }),
      );
      return true;
    } catch {
      try {
        await this.s3Client.send(
          new ListObjectsV2Command({ Bucket: this.bucket, MaxKeys: 1 }),
        );
        return true;
      } catch {
        return false;
      }
    }
  }
}
