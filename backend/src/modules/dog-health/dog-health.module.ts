import { Module } from '@nestjs/common';
import { DogHealthController } from './dog-health.controller';
import { DogHealthService } from './dog-health.service';

@Module({
  controllers: [DogHealthController],
  providers: [DogHealthService],
  exports: [DogHealthService],
})
export class DogHealthModule {}
