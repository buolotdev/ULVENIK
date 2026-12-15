import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  BillingPlatform,
  EntitlementTier,
  SubscriptionStatus,
} from '@prisma/client';
import {
  IsDateString,
  IsEnum,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';

export class VerifyReceiptDto {
  @ApiProperty({ enum: BillingPlatform, example: BillingPlatform.APPLE })
  @IsEnum(BillingPlatform)
  platform!: BillingPlatform;

  @ApiProperty({ example: 'com.ulvenik.trainer_pack.monthly' })
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  productId!: string;

  @ApiProperty({ description: 'Store receipt / purchase token / Stripe session ID' })
  @IsString()
  @MinLength(8)
  receiptOrToken!: string;
}

export class RedeemCodeDto {
  @ApiProperty({ example: 'ULVENIK-LAUNCH-2026' })
  @IsString()
  @MinLength(4)
  @MaxLength(64)
  code!: string;
}

export class BillingWebhookPayloadDto {
  @ApiProperty({ description: 'Platform transaction / subscription ID' })
  @IsString()
  @MinLength(1)
  originalTransactionId!: string;

  @ApiProperty({ enum: SubscriptionStatus })
  @IsEnum(SubscriptionStatus)
  status!: SubscriptionStatus;

  @ApiPropertyOptional({ enum: EntitlementTier })
  @IsEnum(EntitlementTier)
  @IsOptional()
  tier?: EntitlementTier;

  @ApiPropertyOptional()
  @IsDateString()
  @IsOptional()
  currentPeriodEnd?: string;

  @ApiPropertyOptional()
  @IsString()
  @IsOptional()
  eventType?: string;

  @ApiPropertyOptional()
  @IsString()
  @IsOptional()
  externalEventId?: string;
}
