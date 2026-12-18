import { Module } from '@nestjs/common';
import { StoreVerifierService } from './store-verifier.service';
import { SubscriptionsController } from './subscriptions.controller';
import { SubscriptionsService } from './subscriptions.service';

@Module({
  controllers: [SubscriptionsController],
  providers: [StoreVerifierService, SubscriptionsService],
  exports: [SubscriptionsService],
})
export class SubscriptionsModule {}
