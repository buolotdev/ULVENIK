import { BadRequestException } from '@nestjs/common';
import { AccountRole, EntitlementTier, MediaUploadStatus } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { StorageService } from '../../common/storage/storage.service';
import { PrismaService } from '../../database/prisma.service';
import { QueuesService } from '../workers/queues.service';
import { MediaService } from './media.service';
import { verifyMagicBytes } from './mime-magic.util';

describe('MediaService & Magic-Byte Validation (Milestone 4)', () => {
  const user: AuthenticatedUser = {
    userId: 'aaaa1111-1111-4111-8111-111111111111',
    email: 'handler@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd1111-1111-4111-8111-111111111111',
    entitlements: [EntitlementTier.CORE],
  };

  it('validates file magic bytes and rejects spoofed headers', () => {
    const jpegHeader = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
    const pngHeader = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    const pdfHeader = Buffer.from('%PDF-1.7\n', 'ascii');
    const mp4Header = Buffer.from([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70]);

    expect(verifyMagicBytes('image/jpeg', jpegHeader)).toBe(true);
    expect(verifyMagicBytes('image/png', pngHeader)).toBe(true);
    expect(verifyMagicBytes('application/pdf', pdfHeader)).toBe(true);
    expect(verifyMagicBytes('video/mp4', mp4Header)).toBe(true);

    // Spoofed executable disguised as JPEG
    expect(verifyMagicBytes('image/jpeg', Buffer.from('MZ\x90\x00\x03\x00'))).toBe(false);
    expect(verifyMagicBytes('application/pdf', jpegHeader)).toBe(false);
  });

  it('uses opaque UUID keys (zero PII), initiates multipart for large videos, and rejects spoofed uploads on complete', async () => {
    const mediaRows = new Map<string, any>();

    const prismaMock = {
      dog: {
        findFirst: jest.fn().mockResolvedValue({
          id: '22222222-2222-4222-8222-222222222222',
          ownerUserId: user.userId,
        }),
      },
      media: {
        create: jest.fn(({ data }) => {
          const row = { ...data, recordVersion: 1, isDeleted: false };
          mediaRows.set(row.id, row);
          return Promise.resolve(row);
        }),
        findFirst: jest.fn(({ where }) =>
          Promise.resolve(mediaRows.get(where.id) ?? null),
        ),
        update: jest.fn(({ where, data }) => {
          const row = mediaRows.get(where.id);
          Object.assign(row, data);
          mediaRows.set(where.id, row);
          return Promise.resolve(row);
        }),
      },
    } as unknown as PrismaService;

    const storageMock = {
      buildMediaKey: StorageService.prototype.buildMediaKey,
      createMultipartUpload: jest.fn().mockResolvedValue('upload-xyz'),
      getPresignedPartUrls: jest.fn().mockResolvedValue([
        { partNumber: 1, url: 'https://s3.local/part1' },
        { partNumber: 2, url: 'https://s3.local/part2' },
      ]),
      completeMultipartUpload: jest.fn().mockResolvedValue(undefined),
      headObject: jest.fn().mockResolvedValue({ contentLength: 10_000_000 }),
      readHeaderBytes: jest.fn().mockResolvedValue(Buffer.from('NOT_AN_MP4_FILE!')),
      deleteObject: jest.fn().mockResolvedValue(undefined),
    } as unknown as StorageService;

    const queuesMock = {
      enqueueMediaProcessing: jest.fn().mockResolvedValue('job-1'),
    } as unknown as QueuesService;

    const service = new MediaService(prismaMock, storageMock, queuesMock);

    const init = await service.initiateUpload(user, {
      dogId: '22222222-2222-4222-8222-222222222222',
      originalFileName: 'Murphy_GoldenRetriever_Private.mp4',
      mimeType: 'video/mp4',
      fileSizeBytes: 10 * 1024 * 1024,
    });

    expect(init.upload_mode).toBe('MULTIPART');
    expect(init.upload_id).toBe('upload-xyz');

    const stored = mediaRows.get(init.media_id);
    // Storage key must NEVER contain user email or dog/file names
    expect(stored.cloudStorageKey).not.toContain('Murphy');
    expect(stored.cloudStorageKey).not.toContain('handler@ulvenik.com');
    expect(stored.cloudStorageKey).toMatch(
      /^users\/[0-9a-f-]+\/dogs\/[0-9a-f-]+\/\d{4}\/library\/[0-9a-f-]+\.mp4$/,
    );

    // Completing with spoofed magic bytes rejects and deletes S3 object
    await expect(
      service.completeUpload(user, init.media_id, {
        uploadId: 'upload-xyz',
        parts: [{ partNumber: 1, eTag: '"abc"' }],
      }),
    ).rejects.toThrow(BadRequestException);

    expect(storageMock.deleteObject).toHaveBeenCalledWith(stored.cloudStorageKey);
    expect(mediaRows.get(init.media_id).uploadStatus).toBe(MediaUploadStatus.FAILED);
  });
});
