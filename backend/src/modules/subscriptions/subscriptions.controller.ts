import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  Post,
  Req,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { BillingPlatform } from '@prisma/client';
import { FastifyRequest } from 'fastify';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { Public } from '../../common/auth/public.decorator';
import {
  BillingWebhookPayloadDto,
  CreateStripeCheckoutDto,
  RedeemCodeDto,
  VerifyReceiptDto,
} from './dto/subscription.dto';
import { SubscriptionsService } from './subscriptions.service';

@ApiTags('Subscriptions, Entitlements & Billing Webhooks')
@Controller('subscriptions')
export class SubscriptionsController {
  constructor(private readonly subscriptionsService: SubscriptionsService) {}

  @Get('status')
  @ApiBearerAuth('access-token')
  @ApiOperation({ summary: 'Get active subscriptions, entitlements, and billing history' })
  getStatus(@CurrentUser() user: AuthenticatedUser) {
    return this.subscriptionsService.getStatus(user);
  }

  @Post('verify')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Server-side receipt/token verification for Apple, Google, or Web' })
  verify(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: VerifyReceiptDto,
  ) {
    return this.subscriptionsService.verifyPurchaseReceipt(user, dto);
  }

  @Post('checkout')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Create a Stripe subscription Checkout Session URL' })
  createStripeCheckout(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateStripeCheckoutDto,
  ) {
    return this.subscriptionsService.createStripeCheckout(user, dto);
  }

  @Post('restore')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Restore purchases and refresh authoritative entitlements' })
  restore(@CurrentUser() user: AuthenticatedUser) {
    return this.subscriptionsService.restorePurchases(user);
  }

  @Post('redeem')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Redeem an approved promotional code' })
  redeem(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: RedeemCodeDto,
  ) {
    return this.subscriptionsService.redeemPromoCode(user, dto);
  }

  @Public()
  @Post('webhooks/apple')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Apple App Store Server Notifications webhook receiver' })
  appleWebhook(
    @Headers('x-webhook-secret') secret: string | undefined,
    @Body() dto: BillingWebhookPayloadDto,
  ) {
    return this.subscriptionsService.handleWebhook(
      BillingPlatform.APPLE,
      secret,
      dto,
    );
  }

  @Public()
  @Post('webhooks/google')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Google Play Real-Time Developer Notifications webhook receiver' })
  googleWebhook(
    @Headers('x-webhook-secret') secret: string | undefined,
    @Body() dto: BillingWebhookPayloadDto,
  ) {
    return this.subscriptionsService.handleWebhook(
      BillingPlatform.GOOGLE,
      secret,
      dto,
    );
  }

  @Public()
  @Post('webhooks/stripe')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Stripe web billing webhook receiver' })
  stripeWebhook(
    @Headers('stripe-signature') secret: string | undefined,
    @Req() req: FastifyRequest & { rawBody?: Buffer },
  ) {
    return this.subscriptionsService.handleStripeWebhook(
      secret,
      req.rawBody,
      req.body as Record<string, unknown> | undefined,
    );
  }
}
