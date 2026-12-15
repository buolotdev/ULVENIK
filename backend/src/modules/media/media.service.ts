import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  Optional,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { MediaUploadStatus, Prisma } from '@prisma/client';
import { createHmac, timingSafeEqual } from 'crypto';
import { v4 as uuidv4 } from 'uuid';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { buildPaginatedResult } from '../../common/dto/pagination.dto';
import { StorageService } from '../../common/storage/storage.service';
import {
  assertDogOwned,
  assertOptimisticVersion,
} from '../../common/utils/ownership.util';
import { PrismaService } from '../../database/prisma.service';
import { QueuesService } from '../workers/queues.service';
import {
  AttachMediaLinkDto,
  CompleteMediaUploadDto,
  CreateMediaCollectionDto,
  InitiateMediaUploadDto,
  ListMediaQueryDto,
  UpdateMediaCollectionDto,
  UpdateMediaDto,
} from './dto/media.dto';
import { ALLOWED_MIME_TYPES, verifyMagicBytes } from './mime-magic.util';

const MULTIPART_THRESHOLD_BYTES = 5 * 1024 * 1024; // 5 MB
const MEDIA_RETENTION_DAYS = 30;

@Injectable()
export class MediaService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly queues: QueuesService,
    @Optional() private readonly config?: ConfigService,
  ) {}

  async initiateUpload(user: AuthenticatedUser, dto: InitiateMediaUploadDto) {
    const mime = dto.mimeType.trim().toLowerCase();
    const policy = ALLOWED_MIME_TYPES[mime];
    if (!policy) {
      throw new BadRequestException({
        error_code: 'UNSUPPORTED_MEDIA_TYPE',
        message: `File MIME type "${dto.mimeType}" is not permitted.`,
      });
    }

    if (dto.fileSizeBytes > policy.maxBytes) {
      throw new BadRequestException({
        error_code: 'FILE_TOO_LARGE',
        message: `File exceeds maximum allowed size of ${Math.round(policy.maxBytes / (1024 * 1024))} MB.`,
      });
    }

    if (dto.dogId) {
      await assertDogOwned(this.prisma, dto.dogId, user.userId);
    }

    const mediaId = dto.id ?? uuidv4();
    const existing = dto.id
      ? await this.prisma.media.findFirst({
          where: { id: dto.id, ownerUserId: user.userId, isDeleted: false },
        })
      : null;

    const ext = dto.originalFileName.includes('.')
      ? dto.originalFileName.split('.').pop() ?? 'bin'
      : 'bin';

    const cloudStorageKey =
      existing?.cloudStorageKey ??
      this.storage.buildMediaKey({
        userId: user.userId,
        dogId: dto.dogId,
        sessionId: dto.sessionId,
        mediaId,
        extension: ext,
      });

    const media = existing
      ? existing
      : await this.prisma.media.create({
          data: {
            id: mediaId,
            ownerUserId: user.userId,
            dogId: dto.dogId ?? null,
            fileType: policy.fileType,
            uploadStatus: MediaUploadStatus.INITIATED,
            originalFileName: dto.originalFileName.trim(),
            mimeType: mime,
            fileSizeBytes: BigInt(dto.fileSizeBytes),
            cloudStorageKey,
            checksumSha256: dto.checksumSha256?.toLowerCase() ?? null,
            title: dto.title?.trim() ?? '',
            description: dto.description?.trim() ?? '',
            mediaDate: dto.mediaDate ? new Date(dto.mediaDate) : new Date(),
            isPrivateTrainerOnly: dto.isPrivateTrainerOnly ?? false,
            createdByDeviceId: user.deviceId,
            lastModifiedByDeviceId: user.deviceId,
          },
        });

    const useMultipart =
      dto.multipart === true || dto.fileSizeBytes > MULTIPART_THRESHOLD_BYTES;

    if (useMultipart) {
      const partSize = dto.partSizeBytes ?? MULTIPART_THRESHOLD_BYTES;
      const partCount = Math.max(1, Math.ceil(dto.fileSizeBytes / partSize));
      const uploadId = await this.storage.createMultipartUpload(
        cloudStorageKey,
        mime,
      );
      const partUrls = await this.storage.getPresignedPartUrls(
        cloudStorageKey,
        uploadId,
        partCount,
      );

      return {
        media_id: media.id,
        upload_mode: 'MULTIPART',
        upload_id: uploadId,
        part_size_bytes: partSize,
        parts: partUrls,
        expires_in_seconds: 3600,
      };
    }

    const uploadUrl = await this.storage.getPresignedPutUrl(
      cloudStorageKey,
      mime,
      900,
    );

    return {
      media_id: media.id,
      upload_mode: 'SINGLE_PUT',
      upload_url: uploadUrl,
      expires_in_seconds: 900,
    };
  }

  async completeUpload(
    user: AuthenticatedUser,
    mediaId: string,
    dto: CompleteMediaUploadDto,
  ) {
    const media = await this.findOwnedMedia(user.userId, mediaId);

    if (dto.uploadId && dto.parts?.length) {
      await this.storage.completeMultipartUpload(
        media.cloudStorageKey,
        dto.uploadId,
        dto.parts,
      );
    }

    // Verify object actually arrived in private S3 bucket
    const head = await this.storage.headObject(media.cloudStorageKey);
    if (!head) {
      throw new BadRequestException({
        error_code: 'UPLOAD_OBJECT_MISSING',
        message: 'Uploaded file was not found in private storage.',
      });
    }

    // Magic-byte verification against declared MIME type (Part 7 p. 7)
    const headerBytes = await this.storage.readHeaderBytes(
      media.cloudStorageKey,
      32,
    );
    if (!headerBytes || !verifyMagicBytes(media.mimeType, headerBytes)) {
      await this.storage.deleteObject(media.cloudStorageKey);
      await this.prisma.media.update({
        where: { id: media.id },
        data: { uploadStatus: MediaUploadStatus.FAILED },
      });
      throw new BadRequestException({
        error_code: 'INVALID_FILE_SIGNATURE',
        message:
          'Uploaded file content does not match its declared file type and was rejected.',
      });
    }

    const updated = await this.prisma.media.update({
      where: { id: media.id },
      data: {
        uploadStatus: MediaUploadStatus.PROCESSING,
        fileSizeBytes: BigInt(head.contentLength || Number(media.fileSizeBytes)),
        checksumSha256:
          dto.checksumSha256?.toLowerCase() ?? media.checksumSha256,
        durationSeconds: dto.durationSeconds ?? media.durationSeconds,
        widthPx: dto.widthPx ?? media.widthPx,
        heightPx: dto.heightPx ?? media.heightPx,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    const jobId = await this.queues.enqueueMediaProcessing({
      mediaId: updated.id,
      ownerUserId: user.userId,
      cloudStorageKey: updated.cloudStorageKey,
      mimeType: updated.mimeType,
    });

    return {
      ...this.serializeMedia(updated),
      processing_job_id: jobId,
    };
  }

  async list(
    user: AuthenticatedUser,
    query: ListMediaQueryDto,
    apiBaseUrl?: string,
  ) {
    const where: Prisma.MediaWhereInput = {
      ownerUserId: user.userId,
      isDeleted: false,
      uploadStatus: { not: MediaUploadStatus.FAILED },
      isArchived: query.isArchived ?? false,
      ...(query.dogId ? { dogId: query.dogId } : {}),
      ...(query.fileType ? { fileType: query.fileType } : {}),
      ...(query.isFavourite !== undefined
        ? { isFavourite: query.isFavourite }
        : {}),
      ...(query.collectionId
        ? {
            links: {
              some: { targetType: 'collection', targetId: query.collectionId },
            },
          }
        : {}),
      ...(query.search
        ? {
            OR: [
              { title: { contains: query.search, mode: 'insensitive' } },
              {
                originalFileName: {
                  contains: query.search,
                  mode: 'insensitive',
                },
              },
              { description: { contains: query.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.media.findMany({
        where,
        include: { links: true },
        orderBy: { mediaDate: query.sortOrder },
        skip,
        take: query.limit,
      }),
      this.prisma.media.count({ where }),
    ]);

    const enriched = await Promise.all(
      items.map(async (m) => {
        const isUploaded =
          m.uploadStatus !== MediaUploadStatus.INITIATED &&
          m.uploadStatus !== MediaUploadStatus.FAILED;
        const signedUrl = !isUploaded
          ? null
          : apiBaseUrl
            ? this.buildSignedContentUrl(m.id, apiBaseUrl, 600)
            : await this.storage.getPresignedGetUrl(m.cloudStorageKey, 600);
        return {
          ...this.serializeMedia(m),
          signed_url: signedUrl,
          thumbnail_url: signedUrl,
        };
      }),
    );

    return buildPaginatedResult(
      enriched,
      total,
      query.page,
      query.limit,
    );
  }

  /**
   * Direct binary upload proxied through the API into private S3 storage so browser
   * & mobile clients avoid cross-origin S3 CORS issues and port-9000 exposure.
   */
  async uploadContent(
    user: AuthenticatedUser,
    mediaId: string,
    buffer: Buffer,
    apiBaseUrl?: string,
  ) {
    const media = await this.findOwnedMedia(user.userId, mediaId);
    if (!Buffer.isBuffer(buffer) || buffer.length === 0) {
      throw new BadRequestException({
        error_code: 'EMPTY_UPLOAD',
        message: 'Uploaded binary file cannot be empty.',
      });
    }
    const policy = ALLOWED_MIME_TYPES[media.mimeType];
    if (policy && buffer.length > policy.maxBytes) {
      throw new BadRequestException({
        error_code: 'FILE_TOO_LARGE',
        message: `File exceeds maximum allowed size of ${Math.round(policy.maxBytes / (1024 * 1024))} MB.`,
      });
    }
    let resolvedMime = media.mimeType;
    if (!verifyMagicBytes(resolvedMime, buffer.subarray(0, 32))) {
      // Mobile pickers occasionally save JPEG/WebP/PNG bytes under a mismatched extension;
      // reconcile within safe image/* formats before rejecting spoofed non-image payloads.
      const fallbackImageMime = resolvedMime.startsWith('image/')
        ? (['image/jpeg', 'image/png', 'image/webp', 'image/gif'].find((cand) =>
            verifyMagicBytes(cand, buffer.subarray(0, 32)),
          ) ?? null)
        : null;
      if (!fallbackImageMime) {
        await this.prisma.media.update({
          where: { id: media.id },
          data: { uploadStatus: MediaUploadStatus.FAILED },
        });
        throw new BadRequestException({
          error_code: 'INVALID_FILE_SIGNATURE',
          message:
            'Uploaded file content does not match its declared file type and was rejected.',
        });
      }
      resolvedMime = fallbackImageMime;
    }

    await this.storage.putBuffer(media.cloudStorageKey, buffer, resolvedMime);

    const updated = await this.prisma.media.update({
      where: { id: media.id },
      data: {
        mimeType: resolvedMime,
        uploadStatus: MediaUploadStatus.PROCESSING,
        fileSizeBytes: BigInt(buffer.length),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    await this.queues.enqueueMediaProcessing({
      mediaId: updated.id,
      ownerUserId: user.userId,
      cloudStorageKey: updated.cloudStorageKey,
      mimeType: updated.mimeType,
    });

    return {
      ...this.serializeMedia(updated),
      cloud_storage_key: updated.cloudStorageKey,
      signed_url: apiBaseUrl
        ? this.buildSignedContentUrl(updated.id, apiBaseUrl, 600)
        : undefined,
    };
  }

  private getSigningSecret(): string {
    return (
      this.config?.get<string>('JWT_ACCESS_SECRET') ??
      process.env.JWT_ACCESS_SECRET ??
      'ulvenik-local-media-signing-secret'
    );
  }

  private signContentToken(mediaId: string, expUnixSec: number): string {
    return createHmac('sha256', this.getSigningSecret())
      .update(`${mediaId}:${expUnixSec}`)
      .digest('hex');
  }

  buildSignedContentUrl(
    mediaId: string,
    apiBaseUrl: string,
    expiresInSeconds = 600,
  ): string {
    const exp = Math.floor(Date.now() / 1000) + expiresInSeconds;
    const sig = this.signContentToken(mediaId, exp);
    return `${apiBaseUrl.replace(/\/+$/, '')}/media/${mediaId}/content?exp=${exp}&sig=${sig}`;
  }

  async verifyAndGetContent(mediaId: string, exp?: string, sig?: string) {
    const expNum = Number(exp);
    if (
      !exp ||
      !sig ||
      !Number.isFinite(expNum) ||
      expNum < Math.floor(Date.now() / 1000)
    ) {
      throw new ForbiddenException({
        error_code: 'MEDIA_LINK_EXPIRED',
        message: 'Media access signature is invalid or expired.',
      });
    }
    const expected = this.signContentToken(mediaId, Math.floor(expNum));
    const expectedBuf = Buffer.from(expected, 'utf8');
    const providedBuf = Buffer.from(sig, 'utf8');
    if (
      expectedBuf.length !== providedBuf.length ||
      !timingSafeEqual(expectedBuf, providedBuf)
    ) {
      throw new ForbiddenException({
        error_code: 'MEDIA_LINK_INVALID',
        message: 'Media access signature verification failed.',
      });
    }

    const media = await this.prisma.media.findFirst({
      where: { id: mediaId, isDeleted: false },
    });
    if (!media) {
      throw new NotFoundException({
        error_code: 'MEDIA_NOT_FOUND',
        message: 'Media item not found.',
      });
    }
    const obj = await this.storage.getObjectBuffer(media.cloudStorageKey);
    if (!obj) {
      throw new NotFoundException({
        error_code: 'MEDIA_CONTENT_MISSING',
        message: 'Media binary object has not finished uploading.',
      });
    }
    return {
      buffer: obj.buffer,
      mimeType: media.mimeType || obj.contentType || 'application/octet-stream',
      fileName: media.originalFileName,
    };
  }

  async getById(user: AuthenticatedUser, id: string, apiBaseUrl?: string) {
    const media = await this.prisma.media.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
      include: { links: true },
    });
    if (!media) {
      throw new NotFoundException({
        error_code: 'MEDIA_NOT_FOUND',
        message: 'Media item not found.',
      });
    }

    const isUploaded =
      media.uploadStatus !== MediaUploadStatus.INITIATED &&
      media.uploadStatus !== MediaUploadStatus.FAILED;

    const signedUrl = !isUploaded
      ? null
      : apiBaseUrl
        ? this.buildSignedContentUrl(media.id, apiBaseUrl, 600)
        : await this.storage.getPresignedGetUrl(media.cloudStorageKey, 600);
    const thumbnailUrl = !isUploaded
      ? null
      : apiBaseUrl
        ? signedUrl
        : media.thumbnailStorageKey
          ? await this.storage.getPresignedGetUrl(media.thumbnailStorageKey, 600)
          : null;

    return {
      ...this.serializeMedia(media),
      signed_url: signedUrl,
      thumbnail_url: thumbnailUrl,
      url_expires_in_seconds: 600,
    };
  }

  async update(user: AuthenticatedUser, id: string, dto: UpdateMediaDto) {
    const existing = await this.findOwnedMedia(user.userId, id);
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);

    const updated = await this.prisma.media.update({
      where: { id: existing.id },
      data: {
        title: dto.title?.trim(),
        description: dto.description?.trim(),
        mediaDate: dto.mediaDate ? new Date(dto.mediaDate) : undefined,
        isFavourite: dto.isFavourite,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
    return this.serializeMedia(updated);
  }

  async attachLink(
    user: AuthenticatedUser,
    mediaId: string,
    dto: AttachMediaLinkDto,
  ) {
    await this.findOwnedMedia(user.userId, mediaId);
    return this.prisma.mediaLink.upsert({
      where: {
        mediaId_targetType_targetId: {
          mediaId,
          targetType: dto.targetType,
          targetId: dto.targetId,
        },
      },
      create: {
        mediaId,
        targetType: dto.targetType,
        targetId: dto.targetId,
        section: dto.section ?? '',
      },
      update: { section: dto.section ?? '' },
    });
  }

  async detachLink(user: AuthenticatedUser, mediaId: string, linkId: string) {
    await this.findOwnedMedia(user.userId, mediaId);
    await this.prisma.mediaLink.deleteMany({
      where: { id: linkId, mediaId },
    });
    return { detached: true, link_id: linkId };
  }

  /**
   * Soft-deletes media and schedules cloud blob purge after retention grace window (Part 6 p. 8, 11).
   */
  async softDelete(user: AuthenticatedUser, id: string) {
    const existing = await this.findOwnedMedia(user.userId, id);
    const now = new Date();
    const purgeAt = new Date(
      now.getTime() + MEDIA_RETENTION_DAYS * 24 * 60 * 60 * 1000,
    );

    const updated = await this.prisma.media.update({
      where: { id: existing.id },
      data: {
        isDeleted: true,
        deletedAt: now,
        purgeScheduledAt: purgeAt,
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });

    return {
      id: updated.id,
      is_deleted: true,
      purge_scheduled_at: purgeAt.toISOString(),
      record_version: updated.recordVersion,
    };
  }

  // ── Media Collections ────────────────────────────────────────────────────

  async listCollections(user: AuthenticatedUser, dogId?: string) {
    return this.prisma.mediaCollection.findMany({
      where: {
        ownerUserId: user.userId,
        isDeleted: false,
        ...(dogId ? { dogId } : {}),
      },
      orderBy: { name: 'asc' },
    });
  }

  async createCollection(
    user: AuthenticatedUser,
    dto: CreateMediaCollectionDto,
  ) {
    await assertDogOwned(this.prisma, dto.dogId, user.userId);
    return this.prisma.mediaCollection.create({
      data: {
        id: dto.id,
        ownerUserId: user.userId,
        dogId: dto.dogId,
        name: dto.name.trim(),
        createdByDeviceId: user.deviceId,
        lastModifiedByDeviceId: user.deviceId,
      },
    });
  }

  async updateCollection(
    user: AuthenticatedUser,
    id: string,
    dto: UpdateMediaCollectionDto,
  ) {
    const existing = await this.prisma.mediaCollection.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'MEDIA_COLLECTION_NOT_FOUND',
        message: 'Media collection not found.',
      });
    }
    assertOptimisticVersion(existing.recordVersion, dto.expectedRecordVersion);
    return this.prisma.mediaCollection.update({
      where: { id: existing.id },
      data: {
        name: dto.name.trim(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
  }

  async deleteCollection(user: AuthenticatedUser, id: string) {
    const existing = await this.prisma.mediaCollection.findFirst({
      where: { id, ownerUserId: user.userId, isDeleted: false },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'MEDIA_COLLECTION_NOT_FOUND',
        message: 'Media collection not found.',
      });
    }
    const updated = await this.prisma.mediaCollection.update({
      where: { id: existing.id },
      data: {
        isDeleted: true,
        deletedAt: new Date(),
        lastModifiedByDeviceId: user.deviceId,
        recordVersion: { increment: 1 },
      },
    });
    return { id: updated.id, is_deleted: true, record_version: updated.recordVersion };
  }

  private async findOwnedMedia(ownerUserId: string, id: string) {
    const media = await this.prisma.media.findFirst({
      where: { id, ownerUserId, isDeleted: false },
    });
    if (!media) {
      throw new NotFoundException({
        error_code: 'MEDIA_NOT_FOUND',
        message: 'Media item not found.',
      });
    }
    return media;
  }

  private serializeMedia(media: Record<string, unknown>) {
    return {
      ...media,
      fileSizeBytes: Number(media.fileSizeBytes ?? 0),
    };
  }
}
