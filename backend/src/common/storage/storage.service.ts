import * as crypto from 'crypto';
import { Readable } from 'stream';
import {
  Injectable,
  Logger,
  OnModuleInit,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  AbortMultipartUploadCommand,
  CompleteMultipartUploadCommand,
  CreateBucketCommand,
  CreateMultipartUploadCommand,
  DeleteObjectCommand,
  GetObjectCommand,
  HeadBucketCommand,
  HeadObjectCommand,
  PutObjectCommand,
  S3Client,
  UploadPartCommand,
} from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';

/**
 * Private S3-compatible object storage service (Backend Part 6 pp. 5-10).
 * Strictly enforces opaque UUID paths (zero PII in keys) and short-lived pre-signed URLs.
 */
@Injectable()
export class StorageService implements OnModuleInit {
  private readonly logger = new Logger(StorageService.name);
  private readonly client: S3Client | null;
  private readonly bucket: string;
  private readonly configured: boolean;

  constructor(private readonly config: ConfigService) {
    this.bucket = this.config.get<string>('S3_BUCKET', 'ulvenik-private-media');
    const accessKey = this.config.get<string>('S3_ACCESS_KEY', '').trim();
    const secretKey = this.config.get<string>('S3_SECRET_KEY', '').trim();
    const rawEndpoint = this.config.get<string>('S3_ENDPOINT', '').trim();
    const endpoint =
      rawEndpoint ||
      (this.config.get<string>('NODE_ENV') === 'development'
        ? 'http://localhost:9000'
        : '');

    this.configured = Boolean(accessKey && secretKey && this.bucket);
    this.client = this.configured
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

    if (!this.configured && this.config.get<string>('NODE_ENV') === 'production') {
      this.logger.warn(
        'S3/R2 object storage credentials are not configured yet; media uploads and file exports will return 503 until S3_* variables are set.',
      );
    }
  }

  isConfigured(): boolean {
    return this.configured && this.client !== null;
  }

  private getClient(): S3Client {
    if (!this.client) {
      throw new ServiceUnavailableException({
        error_code: 'OBJECT_STORAGE_NOT_CONFIGURED',
        message:
          'Cloud object storage (S3/R2) is not configured yet on this deployment.',
      });
    }
    return this.client;
  }

  async onModuleInit() {
    if (this.config.get<string>('NODE_ENV') !== 'development' || !this.client) {
      return;
    }
    try {
      await this.client.send(new HeadBucketCommand({ Bucket: this.bucket }));
    } catch {
      try {
        await this.client.send(new CreateBucketCommand({ Bucket: this.bucket }));
        this.logger.log(`Created local private S3 bucket: ${this.bucket}`);
      } catch {
        // S3 container may not be running yet
      }
    }
  }

  /**
   * Builds opaque UUID path: users/{user_uuid}/dogs/{dog_uuid}/{year}/{session_uuid}/{media_uuid}.{ext}
   * Never embeds dog names, breeds, or user emails (Backend Part 2 p. 11 & Part 6 p. 7).
   */
  buildMediaKey(params: {
    userId: string;
    dogId?: string | null;
    sessionId?: string | null;
    mediaId: string;
    extension: string;
    year?: number;
  }): string {
    const safeExt = params.extension.toLowerCase().replace(/[^a-z0-9]/g, '') || 'bin';
    const dogSegment = params.dogId ?? 'general';
    const sessionSegment = params.sessionId ?? 'library';
    const year = params.year ?? new Date().getUTCFullYear();
    return `users/${params.userId}/dogs/${dogSegment}/${year}/${sessionSegment}/${params.mediaId}.${safeExt}`;
  }

  buildThumbnailKey(mediaKey: string): string {
    const dot = mediaKey.lastIndexOf('.');
    const base = dot > 0 ? mediaKey.slice(0, dot) : mediaKey;
    return `${base}_thumb.webp`;
  }

  buildExportKey(userId: string, exportId: string, extension: string): string {
    const safeExt = extension.toLowerCase().replace(/[^a-z0-9.]/g, '') || 'zip';
    return `users/${userId}/exports/${exportId}.${safeExt}`;
  }

  async getPresignedPutUrl(
    key: string,
    contentType: string,
    expiresInSeconds = 900,
  ): Promise<string> {
    const cmd = new PutObjectCommand({
      Bucket: this.bucket,
      Key: key,
      ContentType: contentType,
    });
    return getSignedUrl(this.getClient(), cmd, { expiresIn: expiresInSeconds });
  }

  async getPresignedGetUrl(
    key: string,
    expiresInSeconds = 600,
    downloadFilename?: string,
  ): Promise<string> {
    const cmd = new GetObjectCommand({
      Bucket: this.bucket,
      Key: key,
      ...(downloadFilename
        ? {
            ResponseContentDisposition: `attachment; filename="${downloadFilename.replace(/[^a-zA-Z0-9._-]/g, '_')}"`,
          }
        : {}),
    });
    return getSignedUrl(this.getClient(), cmd, { expiresIn: expiresInSeconds });
  }

  async createMultipartUpload(
    key: string,
    contentType: string,
  ): Promise<string> {
    const res = await this.getClient().send(
      new CreateMultipartUploadCommand({
        Bucket: this.bucket,
        Key: key,
        ContentType: contentType,
      }),
    );
    if (!res.UploadId) {
      throw new Error('Failed to initiate multipart upload');
    }
    return res.UploadId;
  }

  async getPresignedPartUrls(
    key: string,
    uploadId: string,
    partCount: number,
    expiresInSeconds = 3600,
  ): Promise<Array<{ partNumber: number; url: string }>> {
    const urls: Array<{ partNumber: number; url: string }> = [];
    for (let partNumber = 1; partNumber <= partCount; partNumber++) {
      const cmd = new UploadPartCommand({
        Bucket: this.bucket,
        Key: key,
        UploadId: uploadId,
        PartNumber: partNumber,
      });
      const url = await getSignedUrl(this.getClient(), cmd, {
        expiresIn: expiresInSeconds,
      });
      urls.push({ partNumber, url });
    }
    return urls;
  }

  async completeMultipartUpload(
    key: string,
    uploadId: string,
    parts: Array<{ partNumber: number; eTag: string }>,
  ): Promise<void> {
    await this.getClient().send(
      new CompleteMultipartUploadCommand({
        Bucket: this.bucket,
        Key: key,
        UploadId: uploadId,
        MultipartUpload: {
          Parts: parts
            .slice()
            .sort((a, b) => a.partNumber - b.partNumber)
            .map((p) => ({ PartNumber: p.partNumber, ETag: p.eTag })),
        },
      }),
    );
  }

  async abortMultipartUpload(key: string, uploadId: string): Promise<void> {
    if (!this.client) return;
    try {
      await this.client.send(
        new AbortMultipartUploadCommand({
          Bucket: this.bucket,
          Key: key,
          UploadId: uploadId,
        }),
      );
    } catch (err) {
      this.logger.warn(
        `Abort multipart upload failed for ${key}: ${err instanceof Error ? err.message : 'unknown'}`,
      );
    }
  }

  async headObject(key: string): Promise<{ contentLength: number; contentType?: string } | null> {
    if (!this.client) return null;
    try {
      const res = await this.client.send(
        new HeadObjectCommand({ Bucket: this.bucket, Key: key }),
      );
      return {
        contentLength: Number(res.ContentLength ?? 0),
        contentType: res.ContentType,
      };
    } catch {
      return null;
    }
  }

  async readHeaderBytes(key: string, byteCount = 32): Promise<Buffer | null> {
    if (!this.client) return null;
    try {
      const res = await this.client.send(
        new GetObjectCommand({
          Bucket: this.bucket,
          Key: key,
          Range: `bytes=0-${byteCount - 1}`,
        }),
      );
      if (!res.Body) return null;
      const chunks: Uint8Array[] = [];
      for await (const chunk of res.Body as AsyncIterable<Uint8Array>) {
        chunks.push(chunk);
      }
      return Buffer.concat(chunks);
    } catch {
      return null;
    }
  }

  async putBuffer(
    key: string,
    buffer: Buffer,
    contentType: string,
  ): Promise<void> {
    await this.getClient().send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        Body: buffer,
        ContentType: contentType,
      }),
    );
  }

  async getObjectBuffer(
    key: string,
  ): Promise<{ buffer: Buffer; contentType?: string } | null> {
    if (!this.client) return null;
    try {
      const res = await this.client.send(
        new GetObjectCommand({ Bucket: this.bucket, Key: key }),
      );
      if (!res.Body) return null;
      const chunks: Uint8Array[] = [];
      for await (const chunk of res.Body as AsyncIterable<Uint8Array>) {
        chunks.push(chunk);
      }
      return {
        buffer: Buffer.concat(chunks),
        contentType: res.ContentType,
      };
    } catch {
      return null;
    }
  }

  /**
   * Opens a streaming read (supports HTTP Range requests for video/audio scrubbing).
   */
  async getObjectStream(
    key: string,
    range?: string,
  ): Promise<{
    stream: Readable;
    contentLength?: number;
    contentRange?: string;
    contentType?: string;
  } | null> {
    if (!this.client) return null;
    try {
      const res = await this.client.send(
        new GetObjectCommand({
          Bucket: this.bucket,
          Key: key,
          ...(range ? { Range: range } : {}),
        }),
      );
      if (!res.Body) return null;
      const stream =
        res.Body instanceof Readable
          ? res.Body
          : Readable.from(res.Body as AsyncIterable<Uint8Array>);
      return {
        stream,
        contentLength:
          res.ContentLength !== undefined ? Number(res.ContentLength) : undefined,
        contentRange: res.ContentRange,
        contentType: res.ContentType,
      };
    } catch {
      return null;
    }
  }

  /**
   * Computes SHA-256 hex digest of an S3 object using streaming reads.
   */
  async computeObjectSha256(key: string): Promise<string | null> {
    const obj = await this.getObjectStream(key);
    if (!obj) return null;
    const hash = crypto.createHash('sha256');
    for await (const chunk of obj.stream) {
      hash.update(chunk as Uint8Array);
    }
    return hash.digest('hex');
  }

  async deleteObject(key: string): Promise<void> {
    if (!this.client) return;
    try {
      await this.client.send(
        new DeleteObjectCommand({ Bucket: this.bucket, Key: key }),
      );
    } catch (err) {
      this.logger.warn(
        `Failed to delete object ${key}: ${err instanceof Error ? err.message : 'unknown'}`,
      );
    }
  }
}
