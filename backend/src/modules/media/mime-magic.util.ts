import { MediaFileType } from '@prisma/client';

export const ALLOWED_MIME_TYPES: Record<string, { fileType: MediaFileType; maxBytes: number }> = {
  // Photos (max 25 MB)
  'image/jpeg': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  'image/png': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  'image/webp': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  'image/gif': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  'image/heic': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  'image/heif': { fileType: MediaFileType.PHOTO, maxBytes: 25 * 1024 * 1024 },
  // Videos (max 2 GB via multipart)
  'video/mp4': { fileType: MediaFileType.VIDEO, maxBytes: 2 * 1024 * 1024 * 1024 },
  'video/quicktime': { fileType: MediaFileType.VIDEO, maxBytes: 2 * 1024 * 1024 * 1024 },
  'video/webm': { fileType: MediaFileType.VIDEO, maxBytes: 2 * 1024 * 1024 * 1024 },
  'video/x-matroska': { fileType: MediaFileType.VIDEO, maxBytes: 2 * 1024 * 1024 * 1024 },
  // Documents (max 50 MB)
  'application/pdf': { fileType: MediaFileType.DOCUMENT, maxBytes: 50 * 1024 * 1024 },
  'text/plain': { fileType: MediaFileType.DOCUMENT, maxBytes: 10 * 1024 * 1024 },
  'text/csv': { fileType: MediaFileType.DOCUMENT, maxBytes: 25 * 1024 * 1024 },
};

/**
 * Validates file header magic bytes against declared MIME type (Backend Part 6 & Part 7 p. 7).
 */
export function verifyMagicBytes(mimeType: string, header: Buffer): boolean {
  if (!header || header.length < 4) return false;
  const normalized = mimeType.toLowerCase();

  switch (normalized) {
    case 'image/jpeg':
      return header[0] === 0xff && header[1] === 0xd8 && header[2] === 0xff;
    case 'image/png':
      return (
        header.length >= 8 &&
        header[0] === 0x89 &&
        header[1] === 0x50 &&
        header[2] === 0x4e &&
        header[3] === 0x47
      );
    case 'image/gif':
      return header.subarray(0, 4).toString('ascii') === 'GIF8';
    case 'image/webp':
      return (
        header.length >= 12 &&
        header.subarray(0, 4).toString('ascii') === 'RIFF' &&
        header.subarray(8, 12).toString('ascii') === 'WEBP'
      );
    case 'image/heic':
    case 'image/heif':
    case 'video/mp4':
    case 'video/quicktime':
      return (
        header.length >= 8 &&
        header.subarray(4, 8).toString('ascii') === 'ftyp'
      );
    case 'video/webm':
    case 'video/x-matroska':
      return (
        header[0] === 0x1a &&
        header[1] === 0x45 &&
        header[2] === 0xdf &&
        header[3] === 0xa3
      );
    case 'application/pdf':
      return header.subarray(0, 4).toString('ascii') === '%PDF';
    case 'text/plain':
    case 'text/csv':
      // Reject binary NUL bytes in plain text/CSV uploads
      return !header.includes(0x00);
    default:
      return false;
  }
}
