import { Module } from '@nestjs/common';
import {
  TrainerController,
  TrainerSharedController,
} from './trainer.controller';
import { TrainerService } from './trainer.service';

@Module({
  controllers: [TrainerController, TrainerSharedController],
  providers: [TrainerService],
  exports: [TrainerService],
})
export class TrainerModule {}
