import { Module } from '@nestjs/common';
import { ExportsModule } from '../exports/exports.module';
import { MediaModule } from '../media/media.module';
import { WorkersService } from './workers.service';

@Module({
  imports: [ExportsModule, MediaModule],
  providers: [WorkersService],
  exports: [WorkersService],
})
export class WorkersModule {}
