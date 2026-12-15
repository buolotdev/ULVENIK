import * as crypto from 'crypto';
import * as zlib from 'zlib';
import { Injectable } from '@nestjs/common';
import { ExportFormat } from '@prisma/client';

export interface GeneratedExportArtifact {
  buffer: Buffer;
  contentType: string;
  extension: string;
}

/**
 * Generates PDF Summary, CSV Data, JSON Backup, and ZIP Archive artifacts
 * with optional one-time AES-256-GCM password encryption (Export my data.pdf).
 */
@Injectable()
export class ExportGeneratorService {
  async generate(params: {
    format: ExportFormat;
    dataset: Record<string, unknown[]>;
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
          buffer: await this.buildZipArchive(params.meta, params.dataset),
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

  private buildPdfSummary(
    meta: Record<string, unknown>,
    dataset: Record<string, unknown[]>,
  ): Promise<Buffer> {
    const lines: string[] = [
      'ULVENIK - Data Export Summary',
      `Generated At (UTC): ${String(meta.generated_at ?? new Date().toISOString())}`,
      `Categories Included: ${Object.keys(dataset).length}`,
      '',
    ];

    for (const [category, rows] of Object.entries(dataset)) {
      lines.push(`${category.toUpperCase()} (${rows.length} records)`);
      for (const row of rows.slice(0, 25)) {
        const snippet = JSON.stringify(row, this.bigIntReplacer).slice(0, 110);
        lines.push(`  - ${snippet}`);
      }
      if (rows.length > 25) {
        lines.push(
          `  ... and ${rows.length - 25} more records (use JSON/ZIP for complete raw records)`,
        );
      }
      lines.push('');
    }

    return Promise.resolve(this.renderMinimalPdf(lines));
  }

  /**
   * Renders a valid multi-page PDF 1.4 document using standard Helvetica Type1 font
   * with proper object catalog, page tree, xref table, and trailer.
   */
  private renderMinimalPdf(lines: string[]): Buffer {
    const linesPerPage = 48;
    const pages: string[][] = [];
    for (let i = 0; i < lines.length; i += linesPerPage) {
      pages.push(lines.slice(i, i + linesPerPage));
    }
    if (pages.length === 0) pages.push(['ULVENIK - Empty Export']);

    const objects: string[] = [];
    // 1: Catalog, 2: Pages, 3: Font
    objects.push('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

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

  /**
   * Builds a standard PKZIP (DEFLATE) archive using Node's built-in zlib + CRC-32.
   */
  private buildZipArchive(
    meta: Record<string, unknown>,
    dataset: Record<string, unknown[]>,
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
    ];

    const localParts: Buffer[] = [];
    const centralParts: Buffer[] = [];
    let offset = 0;

    for (const entry of entries) {
      const nameBuf = Buffer.from(entry.name, 'utf8');
      const compressed = zlib.deflateRawSync(entry.data, { level: 9 });
      const crc = this.crc32(entry.data);

      // Local file header (30 bytes + filename)
      const localHeader = Buffer.alloc(30);
      localHeader.writeUInt32LE(0x04034b50, 0); // PK\x03\x04
      localHeader.writeUInt16LE(20, 4); // version needed
      localHeader.writeUInt16LE(0, 6); // flags
      localHeader.writeUInt16LE(8, 8); // compression method: DEFLATE
      localHeader.writeUInt16LE(0, 10); // mod time
      localHeader.writeUInt16LE(0, 12); // mod date
      localHeader.writeUInt32LE(crc, 14);
      localHeader.writeUInt32LE(compressed.length, 18);
      localHeader.writeUInt32LE(entry.data.length, 22);
      localHeader.writeUInt16LE(nameBuf.length, 26);
      localHeader.writeUInt16LE(0, 28); // extra length

      localParts.push(localHeader, nameBuf, compressed);

      // Central directory header (46 bytes + filename)
      const centralHeader = Buffer.alloc(46);
      centralHeader.writeUInt32LE(0x02014b50, 0); // PK\x01\x02
      centralHeader.writeUInt16LE(20, 4); // version made by
      centralHeader.writeUInt16LE(20, 6); // version needed
      centralHeader.writeUInt16LE(0, 8); // flags
      centralHeader.writeUInt16LE(8, 10); // DEFLATE
      centralHeader.writeUInt16LE(0, 12); // mod time
      centralHeader.writeUInt16LE(0, 14); // mod date
      centralHeader.writeUInt32LE(crc, 16);
      centralHeader.writeUInt32LE(compressed.length, 20);
      centralHeader.writeUInt32LE(entry.data.length, 24);
      centralHeader.writeUInt16LE(nameBuf.length, 28);
      centralHeader.writeUInt16LE(0, 30); // extra length
      centralHeader.writeUInt16LE(0, 32); // comment length
      centralHeader.writeUInt16LE(0, 34); // disk start
      centralHeader.writeUInt16LE(0, 36); // internal attrs
      centralHeader.writeUInt32LE(0, 38); // external attrs
      centralHeader.writeUInt32LE(offset, 42); // local header offset

      centralParts.push(centralHeader, nameBuf);
      offset += localHeader.length + nameBuf.length + compressed.length;
    }

    const centralBuf = Buffer.concat(centralParts);
    const eocd = Buffer.alloc(22);
    eocd.writeUInt32LE(0x06054b50, 0); // PK\x05\x06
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
      crc ^= buf[i];
      for (let j = 0; j < 8; j++) {
        crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
      }
    }
    return (crc ^ 0xffffffff) >>> 0;
  }

  private bigIntReplacer(_key: string, val: unknown) {
    return typeof val === 'bigint' ? val.toString() : val;
  }
}
