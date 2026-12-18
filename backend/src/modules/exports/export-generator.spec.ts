import { ExportFormat } from '@prisma/client';
import { ExportGeneratorService } from './export-generator.service';

describe('ExportGeneratorService (Milestone 4)', () => {
  const generator = new ExportGeneratorService();
  const sampleDataset = {
    dog_profiles: [{ id: 'dog-1', name: 'Murphy', breed: 'Golden Retriever' }],
    training: [{ id: 'sess-1', name: 'Park Recall', durationMinutes: 25 }],
  };
  const meta = {
    export_id: 'exp-1',
    generated_at: '2026-12-01T12:00:00.000Z',
  };

  it('generates valid JSON, CSV, PDF, and ZIP exports', async () => {
    const jsonArt = await generator.generate({
      format: ExportFormat.JSON,
      dataset: sampleDataset,
      meta,
    });
    expect(jsonArt.extension).toBe('json');
    expect(JSON.parse(jsonArt.buffer.toString('utf8')).categories.dog_profiles).toHaveLength(1);

    const csvArt = await generator.generate({
      format: ExportFormat.CSV,
      dataset: sampleDataset,
      meta,
    });
    expect(csvArt.extension).toBe('csv');
    expect(csvArt.buffer.toString('utf8')).toContain('# CATEGORY: dog_profiles');
    expect(csvArt.buffer.toString('utf8')).toContain('Murphy');

    const pdfArt = await generator.generate({
      format: ExportFormat.PDF,
      dataset: sampleDataset,
      meta,
    });
    expect(pdfArt.extension).toBe('pdf');
    expect(pdfArt.buffer.subarray(0, 4).toString('ascii')).toBe('%PDF');

    const zipArt = await generator.generate({
      format: ExportFormat.ZIP,
      dataset: sampleDataset,
      meta,
    });
    expect(zipArt.extension).toBe('zip');
    // Standard ZIP local file header magic bytes PK\x03\x04
    expect(zipArt.buffer.subarray(0, 2).toString('ascii')).toBe('PK');
  });

  it('AES-256-GCM encrypts exports with user password and decrypts cleanly', async () => {
    const encryptedArt = await generator.generate({
      format: ExportFormat.JSON,
      dataset: sampleDataset,
      meta,
      exportPassword: 'MyExportSecret#2026',
    });

    expect(encryptedArt.extension).toBe('json.enc');
    expect(encryptedArt.buffer.subarray(0, 4).toString('ascii')).toBe('ULVE');
    expect(encryptedArt.buffer.toString('utf8')).not.toContain('Murphy');

    const decrypted = generator.decryptBufferWithPassword(
      encryptedArt.buffer,
      'MyExportSecret#2026',
    );
    expect(JSON.parse(decrypted.toString('utf8')).categories.dog_profiles[0].name).toBe(
      'Murphy',
    );

    expect(() =>
      generator.decryptBufferWithPassword(encryptedArt.buffer, 'WrongPass#2026'),
    ).toThrow();
  });

  it('embeds binary media assets cleanly inside ZIP export archives', async () => {
    const mediaPayload = Buffer.from('FAKE_WEBP_THUMBNAIL_BYTES', 'utf8');
    const zipWithMedia = await generator.generate({
      format: ExportFormat.ZIP,
      dataset: sampleDataset,
      mediaFiles: [
        { archivePath: 'media/photos/dog1_thumb.webp', buffer: mediaPayload },
      ],
      meta,
    });

    expect(zipWithMedia.buffer.subarray(0, 2).toString('ascii')).toBe('PK');
    expect(zipWithMedia.buffer.toString('utf8')).toContain(
      'media/photos/dog1_thumb.webp',
    );
  });
});
