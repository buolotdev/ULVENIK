import { Module } from '@nestjs/common';
import { ExportGeneratorService } from './export-generator.service';
import { ExportsController } from './exports.controller';
import { ExportsService } from './exports.service';

@Module({
  controllers: [ExportsController],
  providers: [ExportGeneratorService, ExportsService],
  exports: [ExportGeneratorService, ExportsService],
})
export class ExportsModule {}
