import { Module } from '@nestjs/common';
import { MalwareScannerService } from './malware-scanner.service';
import { MediaController } from './media.controller';
import { MediaService } from './media.service';

@Module({
  controllers: [MediaController],
  providers: [MediaService, MalwareScannerService],
  exports: [MediaService, MalwareScannerService],
})
export class MediaModule {}
