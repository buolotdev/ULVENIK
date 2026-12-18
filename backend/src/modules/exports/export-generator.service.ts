import * as crypto from 'crypto';
import * as zlib from 'zlib';
import { Injectable } from '@nestjs/common';
import { ExportFormat } from '@prisma/client';
import type PDFKit from 'pdfkit';

export interface GeneratedExportArtifact {
  buffer: Buffer;
  contentType: string;
  extension: string;
}

export interface ExportBinaryAsset {
  archivePath: string;
  buffer: Buffer;
}

const CRC32_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let j = 0; j < 8; j++) {
      c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    }
    table[i] = c >>> 0;
  }
  return table;
})();

/**
 * Generates formatted PDFKit reports, CSV data bundles, JSON backups,
 * and PKZIP (DEFLATE) archives with optional embedded media assets and
 * one-time AES-256-GCM password encryption.
 */
@Injectable()
export class ExportGeneratorService {
  async generate(params: {
    format: ExportFormat;
    dataset: Record<string, unknown[]>;
    mediaFiles?: ExportBinaryAsset[];
    exportPassword?: string;
    meta: Record<string, unknown>;
  }): Promise<GeneratedExportArtifact> {
    let artifact: GeneratedExportArtifact;

    switch (params.format) {
      case ExportFormat.JSON:
        artifact = {
          buffer: Buffer.from(
            JSON.stringify(
              { meta: params.meta, categories: params.dataset },
              this.bigIntReplacer,
              2,
            ),
            'utf8',
          ),
          contentType: 'application/json',
          extension: 'json',
        };
        break;
      case ExportFormat.CSV:
        artifact = {
          buffer: Buffer.from(this.buildCsvBundle(params.dataset), 'utf8'),
          contentType: 'text/csv; charset=utf-8',
          extension: 'csv',
        };
        break;
      case ExportFormat.PDF:
        artifact = {
          buffer: await this.buildPdfSummary(params.meta, params.dataset),
          contentType: 'application/pdf',
          extension: 'pdf',
        };
        break;
      case ExportFormat.ZIP:
      default:
        artifact = {
          buffer: await this.buildZipArchive(
            params.meta,
            params.dataset,
            params.mediaFiles ?? [],
          ),
          contentType: 'application/zip',
          extension: 'zip',
        };
        break;
    }

    if (params.exportPassword) {
      const encrypted = this.encryptBufferWithPassword(
        artifact.buffer,
        params.exportPassword,
      );
      return {
        buffer: encrypted,
        contentType: 'application/octet-stream',
        extension: `${artifact.extension}.enc`,
      };
    }

    return artifact;
  }

  /**
   * Encrypts an export buffer using scrypt key derivation + AES-256-GCM.
   * Binary format: [4B magic "ULVE"][16B salt][12B iv][16B authTag][ciphertext]
   */
  encryptBufferWithPassword(plaintext: Buffer, password: string): Buffer {
    const magic = Buffer.from('ULVE', 'ascii');
    const salt = crypto.randomBytes(16);
    const iv = crypto.randomBytes(12);
    const key = crypto.scryptSync(password, salt, 32, { N: 16384, r: 8, p: 1 });

    const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
    const ciphertext = Buffer.concat([cipher.update(plaintext), cipher.final()]);
    const authTag = cipher.getAuthTag();

    return Buffer.concat([magic, salt, iv, authTag, ciphertext]);
  }

  decryptBufferWithPassword(encrypted: Buffer, password: string): Buffer {
    const magic = encrypted.subarray(0, 4).toString('ascii');
    if (magic !== 'ULVE') {
      throw new Error('Invalid ULVENIK encrypted export container');
    }
    const salt = encrypted.subarray(4, 20);
    const iv = encrypted.subarray(20, 32);
    const authTag = encrypted.subarray(32, 48);
    const ciphertext = encrypted.subarray(48);

    const key = crypto.scryptSync(password, salt, 32, { N: 16384, r: 8, p: 1 });
    const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
    decipher.setAuthTag(authTag);
    return Buffer.concat([decipher.update(ciphertext), decipher.final()]);
  }

  private buildCsvBundle(dataset: Record<string, unknown[]>): string {
    const sections: string[] = [];
    for (const [category, rows] of Object.entries(dataset)) {
      sections.push(`# CATEGORY: ${category}`);
      if (!rows.length) {
        sections.push('(no records)\n');
        continue;
      }
      const flatRows = rows.map((r) =>
        typeof r === 'object' && r !== null
          ? (r as Record<string, unknown>)
          : { value: r },
      );
      const headers = Array.from(
        new Set(flatRows.flatMap((r) => Object.keys(r))),
      );
      sections.push(headers.map((h) => this.csvCell(h)).join(','));
      for (const row of flatRows) {
        sections.push(headers.map((h) => this.csvCell(row[h])).join(','));
      }
      sections.push('');
    }
    return sections.join('\n');
  }

  private csvCell(value: unknown): string {
    if (value === null || value === undefined) return '';
    const str =
      typeof value === 'object'
        ? JSON.stringify(value, this.bigIntReplacer)
        : String(value);
    if (/[",\n\r]/.test(str)) {
      return `"${str.replace(/"/g, '""')}"`;
    }
    return str;
  }

  /**
   * Renders a multi-page PDFKit summary document (with safe structured PDF 1.4 fallback
   * if running inside a CommonJS test runner VM that blocks nested ESM fontkit imports).
   */
  private buildPdfSummary(
    meta: Record<string, unknown>,
    dataset: Record<string, unknown[]>,
  ): Promise<Buffer> {
    let PDFDoc: typeof PDFKit | null = null;
    try {
      // eslint-disable-next-line @typescript-eslint/no-require-imports
      const mod = require('pdfkit') as typeof PDFKit | { default: typeof PDFKit };
      PDFDoc = ('default' in mod ? mod.default : mod) as typeof PDFKit;
    } catch {
      PDFDoc = null;
    }

    if (!PDFDoc) {
      return Promise.resolve(this.renderStructuredFallbackPdf(meta, dataset));
    }

    return new Promise((resolve, reject) => {
      const doc = new PDFDoc({
        size: 'A4',
        margin: 48,
        info: {
          Title: 'ULVENIK Data Export Report',
          Author: 'ULVENIK Platform',
        },
      });
      const chunks: Buffer[] = [];
      doc.on('data', (chunk: Buffer) => chunks.push(chunk));
      doc.on('end', () => resolve(Buffer.concat(chunks)));
      doc.on('error', reject);

      doc
        .font('Helvetica-Bold')
        .fontSize(18)
        .fillColor('#111827')
        .text('ULVENIK - Data Export Report');

      doc
        .moveDown(0.35)
        .font('Helvetica')
        .fontSize(9.5)
        .fillColor('#4B5563')
        .text(`Export ID: ${String(meta.export_id ?? 'N/A')}`)
        .text(
          `Generated At (UTC): ${String(meta.generated_at ?? new Date().toISOString())}`,
        )
        .text(`Categories Included: ${Object.keys(dataset).length}`);

      doc
        .moveDown(0.6)
        .moveTo(48, doc.y)
        .lineTo(547, doc.y)
        .strokeColor('#D1D5DB')
        .stroke()
        .moveDown(0.8);

      const MAX_PDF_ROWS_PER_CATEGORY = 500;
      for (const [category, rows] of Object.entries(dataset)) {
        doc
          .font('Helvetica-Bold')
          .fontSize(12)
          .fillColor('#1F2937')
          .text(`${category.replace(/_/g, ' ').toUpperCase()} (${rows.length})`)
          .moveDown(0.3);

        if (rows.length === 0) {
          doc
            .font('Helvetica-Oblique')
            .fontSize(9)
            .fillColor('#6B7280')
            .text('No records in this range.')
            .moveDown(0.6);
          continue;
        }

        const subset = rows.slice(0, MAX_PDF_ROWS_PER_CATEGORY);
        for (let i = 0; i < subset.length; i += 1) {
          const summary = this.formatPdfRecordLine(subset[i], i + 1);
          doc
            .font('Helvetica')
            .fontSize(8.5)
            .fillColor('#111827')
            .text(summary, { width: 499 });
        }

        if (rows.length > MAX_PDF_ROWS_PER_CATEGORY) {
          doc
            .moveDown(0.2)
            .font('Helvetica-Oblique')
            .fontSize(8.5)
            .fillColor('#6B7280')
            .text(
              `... and ${rows.length - MAX_PDF_ROWS_PER_CATEGORY} additional records omitted from PDF summary (choose JSON or ZIP format for full data).`,
            );
        }
        doc.moveDown(0.8);
      }

      doc.end();
    });
  }

  private renderStructuredFallbackPdf(
    meta: Record<string, unknown>,
    dataset: Record<string, unknown[]>,
  ): Buffer {
    const lines: string[] = [
      'ULVENIK - Data Export Report',
      `Export ID: ${String(meta.export_id ?? 'N/A')}`,
      `Generated At (UTC): ${String(meta.generated_at ?? new Date().toISOString())}`,
      `Categories Included: ${Object.keys(dataset).length}`,
      '',
    ];
    for (const [category, rows] of Object.entries(dataset)) {
      lines.push(`${category.toUpperCase()} (${rows.length})`);
      for (let i = 0; i < Math.min(rows.length, 500); i += 1) {
        const text = this.formatPdfRecordLine(rows[i], i + 1);
        for (let off = 0; off < text.length; off += 95) {
          lines.push(off === 0 ? `  ${text.slice(off, off + 95)}` : `    ${text.slice(off, off + 95)}`);
        }
      }
      lines.push('');
    }

    const linesPerPage = 48;
    const pages: string[][] = [];
    for (let i = 0; i < lines.length; i += linesPerPage) {
      pages.push(lines.slice(i, i + linesPerPage));
    }
    if (pages.length === 0) pages.push(['ULVENIK - Empty Export']);

    const objects: string[] = ['1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n'];
    const pageObjNums: number[] = [];
    const contentObjs: string[] = [];
    const pageObjs: string[] = [];

    let nextObj = 4;
    for (const pageLines of pages) {
      const contentNum = nextObj++;
      const pageNum = nextObj++;
      pageObjNums.push(pageNum);

      const textOps = pageLines
        .map((line, idx) => {
          const escaped = line
            .replace(/[^\x20-\x7E]/g, '?')
            .replace(/\\/g, '\\\\')
            .replace(/\(/g, '\\(')
            .replace(/\)/g, '\\)');
          const y = 760 - idx * 14;
          const size = idx === 0 && pageObjNums.length === 1 ? 14 : 9;
          return `BT /F1 ${size} Tf 48 ${y} Td (${escaped}) Tj ET`;
        })
        .join('\n');

      const streamBuf = Buffer.from(textOps, 'utf8');
      contentObjs.push(
        `${contentNum} 0 obj\n<< /Length ${streamBuf.length} >>\nstream\n${textOps}\nendstream\nendobj\n`,
      );
      pageObjs.push(
        `${pageNum} 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R >> >> /Contents ${contentNum} 0 R >>\nendobj\n`,
      );
    }

    objects.push(
      `2 0 obj\n<< /Type /Pages /Kids [${pageObjNums.map((n) => `${n} 0 R`).join(' ')}] /Count ${pageObjNums.length} >>\nendobj\n`,
    );
    objects.push(
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    );
    for (let i = 0; i < contentObjs.length; i++) {
      objects.push(contentObjs[i]);
      objects.push(pageObjs[i]);
    }

    let pdf = '%PDF-1.4\n';
    const offsets: number[] = [0];
    for (const obj of objects) {
      offsets.push(Buffer.byteLength(pdf, 'utf8'));
      pdf += obj;
    }
    const xrefOffset = Buffer.byteLength(pdf, 'utf8');
    pdf += `xref\n0 ${objects.length + 1}\n`;
    pdf += '0000000000 65535 f \n';
    for (let i = 1; i < offsets.length; i++) {
      pdf += `${String(offsets[i]).padStart(10, '0')} 00000 n \n`;
    }
    pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF\n`;
    return Buffer.from(pdf, 'utf8');
  }

  private formatPdfRecordLine(row: unknown, index: number): string {
    if (!row || typeof row !== 'object') {
      return `${index}. ${String(row)}`;
    }
    const obj = row as Record<string, unknown>;
    const preferredKeys = [
      'name',
      'title',
      'email',
      'category',
      'sessionType',
      'sessionDate',
      'date',
      'recordedAt',
      'dueAt',
      'competitionDate',
      'status',
      'durationMinutes',
      'originalFileName',
      'notes',
    ];
    const picked: string[] = [];
    for (const k of preferredKeys) {
      const val = obj[k];
      if (val !== undefined && val !== null && val !== '') {
        const formatted =
          val instanceof Date ? val.toISOString().slice(0, 10) : String(val);
        picked.push(`${k}=${formatted.slice(0, 60)}`);
      }
      if (picked.length >= 5) break;
    }
    if (picked.length === 0) {
      return `${index}. ${JSON.stringify(obj, this.bigIntReplacer).slice(0, 180)}`;
    }
    return `${index}. ${picked.join(' | ')}`;
  }

  /**
   * Builds a standard PKZIP (DEFLATE) archive using Node built-in zlib + fast CRC-32 lookup.
   */
  private buildZipArchive(
    meta: Record<string, unknown>,
    dataset: Record<string, unknown[]>,
    mediaFiles: ExportBinaryAsset[],
  ): Promise<Buffer> {
    const entries: Array<{ name: string; data: Buffer }> = [
      {
        name: 'manifest.json',
        data: Buffer.from(JSON.stringify(meta, this.bigIntReplacer, 2), 'utf8'),
      },
      ...Object.entries(dataset).map(([category, rows]) => ({
        name: `data/${category}.json`,
        data: Buffer.from(JSON.stringify(rows, this.bigIntReplacer, 2), 'utf8'),
      })),
      ...mediaFiles.map((file) => ({
        name: file.archivePath,
        data: file.buffer,
      })),
    ];

    const localParts: Buffer[] = [];
    const centralParts: Buffer[] = [];
    let offset = 0;

    for (const entry of entries) {
      const nameBuf = Buffer.from(entry.name, 'utf8');
      const compressed = zlib.deflateRawSync(entry.data, { level: 6 });
      const crc = this.crc32(entry.data);

      const localHeader = Buffer.alloc(30);
      localHeader.writeUInt32LE(0x04034b50, 0);
      localHeader.writeUInt16LE(20, 4);
      localHeader.writeUInt16LE(0, 6);
      localHeader.writeUInt16LE(8, 8);
      localHeader.writeUInt16LE(0, 10);
      localHeader.writeUInt16LE(0, 12);
      localHeader.writeUInt32LE(crc, 14);
      localHeader.writeUInt32LE(compressed.length, 18);
      localHeader.writeUInt32LE(entry.data.length, 22);
      localHeader.writeUInt16LE(nameBuf.length, 26);
      localHeader.writeUInt16LE(0, 28);

      localParts.push(localHeader, nameBuf, compressed);

      const centralHeader = Buffer.alloc(46);
      centralHeader.writeUInt32LE(0x02014b50, 0);
      centralHeader.writeUInt16LE(20, 4);
      centralHeader.writeUInt16LE(20, 6);
      centralHeader.writeUInt16LE(0, 8);
      centralHeader.writeUInt16LE(8, 10);
      centralHeader.writeUInt16LE(0, 12);
      centralHeader.writeUInt16LE(0, 14);
      centralHeader.writeUInt32LE(crc, 16);
      centralHeader.writeUInt32LE(compressed.length, 20);
      centralHeader.writeUInt32LE(entry.data.length, 24);
      centralHeader.writeUInt16LE(nameBuf.length, 28);
      centralHeader.writeUInt16LE(0, 30);
      centralHeader.writeUInt16LE(0, 32);
      centralHeader.writeUInt16LE(0, 34);
      centralHeader.writeUInt16LE(0, 36);
      centralHeader.writeUInt32LE(0, 38);
      centralHeader.writeUInt32LE(offset, 42);

      centralParts.push(centralHeader, nameBuf);
      offset += localHeader.length + nameBuf.length + compressed.length;
    }

    const centralBuf = Buffer.concat(centralParts);
    const eocd = Buffer.alloc(22);
    eocd.writeUInt32LE(0x06054b50, 0);
    eocd.writeUInt16LE(0, 4);
    eocd.writeUInt16LE(0, 6);
    eocd.writeUInt16LE(entries.length, 8);
    eocd.writeUInt16LE(entries.length, 10);
    eocd.writeUInt32LE(centralBuf.length, 12);
    eocd.writeUInt32LE(offset, 16);
    eocd.writeUInt16LE(0, 20);

    return Promise.resolve(Buffer.concat([...localParts, centralBuf, eocd]));
  }

  private crc32(buf: Buffer): number {
    let crc = 0xffffffff;
    for (let i = 0; i < buf.length; i++) {
      crc = CRC32_TABLE[(crc ^ buf[i]) & 0xff] ^ (crc >>> 8);
    }
    return (crc ^ 0xffffffff) >>> 0;
  }

  private bigIntReplacer(_key: string, val: unknown) {
    return typeof val === 'bigint' ? val.toString() : val;
  }
}
