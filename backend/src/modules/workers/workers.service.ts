import { Injectable, Logger, OnModuleDestroy, Optional } from '@nestjs/common';
import {
  ExportJobStatus,
  GoalStatus,
  MediaUploadStatus,
  Prisma,
} from '@prisma/client';
import { Job, Worker } from 'bullmq';
import { execFile } from 'child_process';
import { promises as fs } from 'fs';
import * as os from 'os';
import * as path from 'path';
import sharp from 'sharp';
import { pipeline } from 'stream/promises';
import { promisify } from 'util';
import { AuditService } from '../../common/audit/audit.service';
import { StorageService } from '../../common/storage/storage.service';
import { PrismaService } from '../../database/prisma.service';
import { ExportsService } from '../exports/exports.service';
import { MalwareScannerService } from '../media/malware-scanner.service';
import { NotificationsService } from '../notifications/notifications.service';
import { PushService } from '../notifications/push.service';
import {
  DataExportJobData,
  MediaProcessJobData,
  PushNotificationJobData,
  QUEUE_NAMES,
  QueuesService,
  StatsRebuildJobData,
} from './queues.service';

const execFileAsync = promisify(execFile);

/**
 * Background worker processors for scalable asynchronous execution (Backend Part 5 p. 15 & Part 6):
 *  - Media processing (malware scan + Sharp EXIF/WebP thumb + FFmpeg poster/probe -> READY)
 *  - Data export generation (PDFKit/CSV/JSON/ZIP + media bundling + optional AES encryption)
 *  - Derived statistics cache rebuild (always rebuildable from sessions & goals)
 *  - Soft-delete retention purge sweeps (S3 blobs + expired rows + audit logs)
 *  - Push notifications & scheduled reminders / weekly digests
 */
@Injectable()
export class WorkersService implements OnModuleDestroy {
  private readonly logger = new Logger(WorkersService.name);
  private readonly workers: Worker[] = [];

  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly queues: QueuesService,
    private readonly exportsService: ExportsService,
    private readonly audit: AuditService,
    @Optional() private readonly malwareScanner?: MalwareScannerService,
    @Optional() private readonly pushService?: PushService,
    @Optional() private readonly notificationsService?: NotificationsService,
  ) {}

  startAllWorkers() {
    const connection = this.queues.getConnectionOptions();

    const mediaWorker = new Worker<MediaProcessJobData>(
      QUEUE_NAMES.MEDIA_PROCESSING,
      (job) => this.handleMediaProcessing(job),
      { connection, concurrency: 4 },
    );

    const exportWorker = new Worker<DataExportJobData>(
      QUEUE_NAMES.DATA_EXPORTS,
      (job) => this.handleDataExport(job),
      { connection, concurrency: 2 },
    );

    const statsWorker = new Worker<StatsRebuildJobData>(
      QUEUE_NAMES.STATISTICS_REBUILD,
      (job) => this.handleStatsRebuild(job),
      { connection, concurrency: 5 },
    );

    const purgeWorker = new Worker(
      QUEUE_NAMES.RETENTION_PURGE,
      () => this.runRetentionPurgeSweep(),
      { connection, concurrency: 1 },
    );

    const notificationWorker = new Worker<PushNotificationJobData>(
      QUEUE_NAMES.NOTIFICATIONS,
      (job) => this.handleNotificationJob(job),
      { connection, concurrency: 5 },
    );

    this.workers.push(
      mediaWorker,
      exportWorker,
      statsWorker,
      purgeWorker,
      notificationWorker,
    );
    void this.queues.ensureRepeatableSchedules();
    this.logger.log('Started all 5 ULVENIK BullMQ background workers');
  }

  async handleNotificationJob(job: Job<PushNotificationJobData>) {
    if (job.name === 'dispatch-health-reminders') {
      return this.notificationsService?.dispatchDueHealthReminders(15) ?? 0;
    }
    if (job.name === 'dispatch-weekly-digest') {
      return this.notificationsService?.dispatchWeeklyDigests() ?? 0;
    }
    if (this.pushService && job.data?.ownerUserId) {
      return this.pushService.sendToUser({
        ownerUserId: job.data.ownerUserId,
        category: job.data.category,
        title: job.data.title,
        body: job.data.body,
        payload: job.data.payload,
      });
    }
    return null;
  }

  async handleMediaProcessing(job: Job<MediaProcessJobData>) {
    const { mediaId, cloudStorageKey } = job.data;
    const media = await this.prisma.media.findUnique({ where: { id: mediaId } });
    if (!media || media.isDeleted) return;

    const head = await this.storage.headObject(cloudStorageKey);
    if (!head) {
      await this.prisma.media.update({
        where: { id: mediaId },
        data: { uploadStatus: MediaUploadStatus.FAILED },
      });
      return;
    }

    let fileSizeBytes = head.contentLength || Number(media.fileSizeBytes);
    let thumbnailStorageKey = media.thumbnailStorageKey ?? null;
    let widthPx = media.widthPx ?? null;
    let heightPx = media.heightPx ?? null;
    let durationSeconds = media.durationSeconds ?? null;

    if (media.mimeType.startsWith('image/')) {
      const obj = await this.storage.getObjectBuffer(cloudStorageKey);
      if (obj) {
        if (this.malwareScanner?.isEnabled()) {
          const scan = await this.malwareScanner.scanBuffer(obj.buffer);
          if (!scan.clean) {
            await this.quarantineInfectedMedia(
              media.id,
              media.ownerUserId,
              cloudStorageKey,
              scan.signature,
            );
            return;
          }
        }

        const imgResult = await this.processImageBuffer(
          obj.buffer,
          cloudStorageKey,
          media.mimeType,
        );
        thumbnailStorageKey = imgResult.thumbnailStorageKey ?? thumbnailStorageKey;
        widthPx = imgResult.widthPx ?? widthPx;
        heightPx = imgResult.heightPx ?? heightPx;
        if (imgResult.updatedByteLength) {
          fileSizeBytes = imgResult.updatedByteLength;
        }
      }
    } else if (media.mimeType.startsWith('video/')) {
      const vidResult = await this.processVideoMedia(
        cloudStorageKey,
        fileSizeBytes,
      );
      if (vidResult.infectedSignature) {
        await this.quarantineInfectedMedia(
          media.id,
          media.ownerUserId,
          cloudStorageKey,
          vidResult.infectedSignature,
        );
        return;
      }
      thumbnailStorageKey = vidResult.thumbnailStorageKey ?? thumbnailStorageKey;
      widthPx = vidResult.widthPx ?? widthPx;
      heightPx = vidResult.heightPx ?? heightPx;
      durationSeconds = vidResult.durationSeconds ?? durationSeconds;
    } else if (
      this.malwareScanner?.isEnabled() &&
      fileSizeBytes <= 50 * 1024 * 1024
    ) {
      const obj = await this.storage.getObjectBuffer(cloudStorageKey);
      if (obj) {
        const scan = await this.malwareScanner.scanBuffer(obj.buffer);
        if (!scan.clean) {
          await this.quarantineInfectedMedia(
            media.id,
            media.ownerUserId,
            cloudStorageKey,
            scan.signature,
          );
          return;
        }
      }
    }

    await this.prisma.media.update({
      where: { id: mediaId },
      data: {
        uploadStatus: MediaUploadStatus.READY,
        fileSizeBytes: BigInt(fileSizeBytes),
        thumbnailStorageKey,
        widthPx,
        heightPx,
        durationSeconds,
      },
    });
  }

  private async quarantineInfectedMedia(
    mediaId: string,
    ownerUserId: string,
    cloudStorageKey: string,
    signature?: string,
  ) {
    await this.storage.deleteObject(cloudStorageKey);
    await this.prisma.media.update({
      where: { id: mediaId },
      data: { uploadStatus: MediaUploadStatus.FAILED },
    });
    await this.audit.record({
      actorUserId: ownerUserId,
      action: 'MEDIA_MALWARE_DETECTED',
      resourceType: 'media',
      resourceId: mediaId,
      metadata: { signature: signature ?? 'unknown' },
    });
  }

  private async processImageBuffer(
    buffer: Buffer,
    cloudStorageKey: string,
    mimeType: string,
  ): Promise<{
    thumbnailStorageKey?: string;
    widthPx?: number;
    heightPx?: number;
    updatedByteLength?: number;
  }> {
    try {
      const meta = await sharp(buffer).metadata();
      const oriented = sharp(buffer).rotate();
      let updatedByteLength: number | undefined;

      // Strip EXIF GPS/orientation metadata for non-animated photos
      if (
        meta.orientation &&
        meta.orientation > 1 &&
        mimeType !== 'image/gif'
      ) {
        let reencoded: Buffer;
        if (mimeType === 'image/png') {
          reencoded = await oriented.png({ compressionLevel: 9 }).toBuffer();
        } else if (mimeType === 'image/webp') {
          reencoded = await oriented.webp({ quality: 88 }).toBuffer();
        } else {
          reencoded = await oriented.jpeg({ quality: 90 }).toBuffer();
        }
        await this.storage.putBuffer(cloudStorageKey, reencoded, mimeType);
        updatedByteLength = reencoded.length;
      }

      const orientedMeta = await sharp(buffer).rotate().metadata();
      const thumbBuffer = await sharp(buffer)
        .rotate()
        .resize({ width: 480, height: 480, fit: 'inside', withoutEnlargement: true })
        .webp({ quality: 78 })
        .toBuffer();

      const thumbnailStorageKey = this.storage.buildThumbnailKey(cloudStorageKey);
      await this.storage.putBuffer(thumbnailStorageKey, thumbBuffer, 'image/webp');

      return {
        thumbnailStorageKey,
        widthPx: orientedMeta.width ?? meta.width,
        heightPx: orientedMeta.height ?? meta.height,
        updatedByteLength,
      };
    } catch (error) {
      this.logger.warn(
        `Sharp processing fallback for ${cloudStorageKey}: ${error instanceof Error ? error.message : 'unknown'}`,
      );
      return {};
    }
  }

  private async processVideoMedia(
    cloudStorageKey: string,
    fileSizeBytes: number,
  ): Promise<{
    thumbnailStorageKey?: string;
    widthPx?: number;
    heightPx?: number;
    durationSeconds?: number;
    infectedSignature?: string;
  }> {
    const tmpDir = await fs.mkdtemp(path.join(os.tmpdir(), 'ulvenik-vid-'));
    const ext = path.extname(cloudStorageKey) || '.mp4';
    const inputPath = path.join(tmpDir, `source${ext}`);
    const thumbPath = path.join(tmpDir, 'thumb.webp');

    try {
      const objStream = await this.storage.getObjectStream(cloudStorageKey);
      if (!objStream) return {};

      const handle = await fs.open(inputPath, 'w');
      try {
        await pipeline(objStream.stream, handle.createWriteStream());
      } finally {
        await handle.close();
      }

      if (
        this.malwareScanner?.isEnabled() &&
        fileSizeBytes <= 50 * 1024 * 1024
      ) {
        const videoBuf = await fs.readFile(inputPath);
        const scan = await this.malwareScanner.scanBuffer(videoBuf);
        if (!scan.clean) {
          return { infectedSignature: scan.signature ?? 'malware' };
        }
      }

      let widthPx: number | undefined;
      let heightPx: number | undefined;
      let durationSeconds: number | undefined;

      try {
        const { stdout } = await execFileAsync(
          process.env.FFPROBE_PATH || 'ffprobe',
          [
            '-v',
            'quiet',
            '-print_format',
            'json',
            '-show_format',
            '-show_streams',
            inputPath,
          ],
          { timeout: 15_000 },
        );
        const parsed = JSON.parse(stdout) as {
          format?: { duration?: string };
          streams?: Array<{ codec_type?: string; width?: number; height?: number }>;
        };
        const vidStream = parsed.streams?.find((s) => s.codec_type === 'video');
        if (vidStream?.width) widthPx = Number(vidStream.width);
        if (vidStream?.height) heightPx = Number(vidStream.height);
        if (parsed.format?.duration) {
          const d = Math.round(Number(parsed.format.duration));
          if (Number.isFinite(d) && d > 0) durationSeconds = d;
        }
      } catch (probeErr) {
        this.logger.debug(
          `ffprobe skipped for ${cloudStorageKey}: ${probeErr instanceof Error ? probeErr.message : 'unavailable'}`,
        );
      }

      let thumbnailStorageKey: string | undefined;
      try {
        const seekAt =
          durationSeconds !== undefined && durationSeconds < 2
            ? '00:00:00'
            : '00:00:01';
        await execFileAsync(
          process.env.FFMPEG_PATH || 'ffmpeg',
          [
            '-y',
            '-ss',
            seekAt,
            '-i',
            inputPath,
            '-frames:v',
            '1',
            '-vf',
            "scale='min(480,iw)':-2",
            '-c:v',
            'libwebp',
            '-quality',
            '75',
            thumbPath,
          ],
          { timeout: 20_000 },
        );
        const thumbBuf = await fs.readFile(thumbPath);
        if (thumbBuf.length > 0) {
          thumbnailStorageKey = this.storage.buildThumbnailKey(cloudStorageKey);
          await this.storage.putBuffer(
            thumbnailStorageKey,
            thumbBuf,
            'image/webp',
          );
        }
      } catch (ffErr) {
        this.logger.debug(
          `ffmpeg poster generation skipped for ${cloudStorageKey}: ${ffErr instanceof Error ? ffErr.message : 'unavailable'}`,
        );
      }

      return { thumbnailStorageKey, widthPx, heightPx, durationSeconds };
    } finally {
      await fs.rm(tmpDir, { recursive: true, force: true }).catch(() => undefined);
    }
  }

  async handleDataExport(job: Job<DataExportJobData>) {
    await this.exportsService.executeExportJob(
      job.data.exportJobId,
      job.data.exportPassword,
    );
  }

  /**
   * Rebuilds derived statistics caches strictly from authoritative Sessions & Goals (Backend Part 2 p. 10).
   */
  async handleStatsRebuild(job: Job<StatsRebuildJobData>) {
    const { ownerUserId, dogId } = job.data;

    const sessionWhere: Prisma.SessionWhereInput = {
      ownerUserId,
      isDeleted: false,
      isDraft: false,
      ...(dogId ? { dogId } : {}),
    };

    const [sessionAgg, completedGoals, activeGoals] = await Promise.all([
      this.prisma.session.aggregate({
        where: sessionWhere,
        _count: { id: true },
        _sum: { durationMinutes: true },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId,
          isDeleted: false,
          status: GoalStatus.COMPLETED,
          ...(dogId ? { dogId } : {}),
        },
      }),
      this.prisma.goal.count({
        where: {
          ownerUserId,
          isDeleted: false,
          status: GoalStatus.ACTIVE,
          ...(dogId ? { dogId } : {}),
        },
      }),
    ]);

    const scopeType = dogId ? 'dog' : 'dashboard';
    const scopeId = dogId ?? null;
    const metrics = {
      session_count: sessionAgg._count.id,
      total_minutes: sessionAgg._sum.durationMinutes ?? 0,
      completed_goals: completedGoals,
      active_goals: activeGoals,
    };

    const existing = await this.prisma.statisticCache.findFirst({
      where: { ownerUserId, scopeType, scopeId },
    });

    if (existing) {
      await this.prisma.statisticCache.update({
        where: { id: existing.id },
        data: { metrics, calculatedAt: new Date() },
      });
    } else {
      await this.prisma.statisticCache.create({
        data: { ownerUserId, scopeType, scopeId, metrics },
      });
    }
  }

  /**
   * Permanent purge job for records whose soft-delete retention grace window has expired
   * (Backend Part 4 pp. 11-12 & Part 6 p. 11).
   */
  async runRetentionPurgeSweep() {
    const now = new Date();

    // 1. Purge soft-deleted media blobs past purgeScheduledAt
    const expiredMedia = await this.prisma.media.findMany({
      where: {
        isDeleted: true,
        purgeScheduledAt: { lte: now },
      },
      take: 100,
    });

    for (const m of expiredMedia) {
      await this.storage.deleteObject(m.cloudStorageKey);
      if (m.thumbnailStorageKey) {
        await this.storage.deleteObject(m.thumbnailStorageKey);
      }
      await this.prisma.media.delete({ where: { id: m.id } });
    }

    // 2. Purge expired data export files from private S3
    const expiredExports = await this.prisma.dataExportJob.findMany({
      where: {
        status: ExportJobStatus.READY,
        expiresAt: { lte: now },
      },
      take: 100,
    });

    for (const exp of expiredExports) {
      if (exp.outputStorageKey) {
        await this.storage.deleteObject(exp.outputStorageKey);
      }
      await this.prisma.dataExportJob.update({
        where: { id: exp.id },
        data: { status: ExportJobStatus.EXPIRED, outputStorageKey: null },
      });
    }

    // 3. Hard-purge soft-deleted accounts past their 30-day retention window
    const expiredAccounts = await this.prisma.account.findMany({
      where: {
        isDeleted: true,
        purgeScheduledAt: { lte: now },
      },
      take: 50,
    });

    for (const acc of expiredAccounts) {
      const accountMedia = await this.prisma.media.findMany({
        where: { ownerUserId: acc.id },
        select: { cloudStorageKey: true, thumbnailStorageKey: true },
      });
      for (const item of accountMedia) {
        await this.storage.deleteObject(item.cloudStorageKey);
        if (item.thumbnailStorageKey) {
          await this.storage.deleteObject(item.thumbnailStorageKey);
        }
      }

      await this.prisma.account.delete({ where: { id: acc.id } });
      await this.audit.record({
        action: 'ACCOUNT_HARD_PURGED',
        resourceType: 'account',
        resourceId: acc.id,
        metadata: { purged_at: now.toISOString() },
      });
    }

    return {
      purged_media: expiredMedia.length,
      expired_exports: expiredExports.length,
      purged_accounts: expiredAccounts.length,
    };
  }

  async onModuleDestroy() {
    await Promise.all(
      this.workers.map((w) => w.close().catch(() => undefined)),
    );
  }
}
