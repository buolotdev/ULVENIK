import {
  BadRequestException,
  Injectable,
  NotFoundException,
  Optional,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  BillingPlatform,
  EntitlementTier,
  Prisma,
  SubscriptionStatus,
} from '@prisma/client';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { sha256Hex } from '../../common/crypto/password.util';
import { PrismaService } from '../../database/prisma.service';
import {
  BillingWebhookPayloadDto,
  RedeemCodeDto,
  VerifyReceiptDto,
} from './dto/subscription.dto';
import { StoreVerifierService } from './store-verifier.service';

const ACTIVE_SUB_STATUSES = new Set<SubscriptionStatus>([
  SubscriptionStatus.ACTIVE,
  SubscriptionStatus.TRIAL,
  SubscriptionStatus.GRACE_PERIOD,
]);

@Injectable()
export class SubscriptionsService {
  private readonly storeVerifier: StoreVerifierService;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
    private readonly audit: AuditService,
    @Optional() storeVerifier?: StoreVerifierService,
  ) {
    this.storeVerifier = storeVerifier ?? new StoreVerifierService(this.config);
  }

  async getStatus(user: AuthenticatedUser) {
    const [subscriptions, entitlements, history] = await Promise.all([
      this.prisma.subscription.findMany({
        where: { ownerUserId: user.userId },
        orderBy: { updatedAt: 'desc' },
      }),
      this.prisma.entitlement.findMany({
        where: { ownerUserId: user.userId },
      }),
      this.prisma.billingHistory.findMany({
        where: { ownerUserId: user.userId },
        orderBy: { occurredAt: 'desc' },
        take: 25,
      }),
    ]);

    return {
      entitlements: user.entitlements,
      entitlement_records: entitlements,
      subscriptions,
      billing_history: history,
    };
  }

  /**
   * Server-side receipt verification entry point (Backend Part 4 & Subscription Details p. 18).
   * Calls authoritative Apple / Google / Stripe APIs and never unlocks a Pack from unverified callbacks.
   */
  async verifyPurchaseReceipt(user: AuthenticatedUser, dto: VerifyReceiptDto) {
    const verified = await this.storeVerifier.verifyPurchase(
      dto.platform,
      dto.productId,
      dto.receiptOrToken,
    );

    const tier = this.mapProductToTier(verified.productId);

    const sub = await this.prisma.subscription.upsert({
      where: { originalTransactionId: verified.originalTransactionId },
      create: {
        ownerUserId: user.userId,
        platform: verified.platform,
        productId: verified.productId,
        tier,
        status: verified.status,
        originalTransactionId: verified.originalTransactionId,
        latestReceiptMetadata: verified.rawMetadata as Prisma.InputJsonValue,
        currentPeriodStart: verified.currentPeriodStart,
        currentPeriodEnd: verified.currentPeriodEnd,
      },
      update: {
        status: verified.status,
        latestReceiptMetadata: verified.rawMetadata as Prisma.InputJsonValue,
        currentPeriodEnd: verified.currentPeriodEnd,
      },
    });

    await this.syncEntitlementForSubscription(
      user.userId,
      tier,
      verified.status,
      verified.currentPeriodEnd,
    );

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'SUBSCRIPTION_VERIFIED',
      resourceType: 'subscription',
      resourceId: sub.id,
      metadata: { platform: verified.platform, tier, status: verified.status },
    });

    return sub;
  }

  /**
   * Restore Purchases: reconciles confirmed platform subscriptions & refreshes entitlements.
   */
  async restorePurchases(user: AuthenticatedUser) {
    const subs = await this.prisma.subscription.findMany({
      where: { ownerUserId: user.userId },
    });

    const now = new Date();
    for (const sub of subs) {
      const effectiveStatus =
        ACTIVE_SUB_STATUSES.has(sub.status) &&
        (!sub.currentPeriodEnd || sub.currentPeriodEnd > now)
          ? sub.status
          : SubscriptionStatus.EXPIRED;

      await this.syncEntitlementForSubscription(
        user.userId,
        sub.tier,
        effectiveStatus,
        sub.currentPeriodEnd ?? undefined,
      );
    }

    return this.getStatus(user);
  }

  async redeemPromoCode(user: AuthenticatedUser, dto: RedeemCodeDto) {
    const codeHash = sha256Hex(dto.code.trim().toUpperCase());
    const promo = await this.prisma.redeemCode.findUnique({
      where: { codeHash },
    });

    if (
      !promo ||
      !promo.isActive ||
      promo.usedCount >= promo.maxUses ||
      (promo.expiresAt && promo.expiresAt < new Date())
    ) {
      throw new BadRequestException({
        error_code: 'REDEEM_CODE_INVALID',
        message: 'This promotional code is invalid, already used, or expired.',
      });
    }

    const expiresAt = new Date(
      Date.now() + promo.durationDays * 24 * 60 * 60 * 1000,
    );

    await this.prisma.$transaction([
      this.prisma.redeemCode.update({
        where: { id: promo.id },
        data: { usedCount: { increment: 1 } },
      }),
      this.prisma.entitlement.upsert({
        where: {
          ownerUserId_tier: { ownerUserId: user.userId, tier: promo.tier },
        },
        create: {
          ownerUserId: user.userId,
          tier: promo.tier,
          isActive: true,
          expiresAt,
          source: 'promo_code',
        },
        update: {
          isActive: true,
          expiresAt,
          source: 'promo_code',
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'PROMO_CODE_REDEEMED',
      resourceType: 'entitlement',
      metadata: { tier: promo.tier, duration_days: promo.durationDays },
    });

    return {
      redeemed: true,
      tier: promo.tier,
      expires_at: expiresAt.toISOString(),
    };
  }

  /**
   * Handles server-to-server billing webhooks (Apple, Google, Stripe).
   * Enforces Downgrade/Expiry Data Retention Rule: expiring a pack ONLY disables Entitlement.isActive
   * and NEVER deletes existing Trainer or Sport records (Subscription Details pp. 10-11).
   */
  async handleWebhook(
    platform: BillingPlatform,
    webhookSecretHeader: string | undefined,
    dto: BillingWebhookPayloadDto,
    rawBody?: Buffer,
  ) {
    this.storeVerifier.verifyWebhookAuthenticity(
      platform,
      webhookSecretHeader,
      rawBody,
    );

    const sub = await this.prisma.subscription.findUnique({
      where: { originalTransactionId: dto.originalTransactionId },
    });
    if (!sub) {
      throw new NotFoundException({
        error_code: 'SUBSCRIPTION_NOT_FOUND',
        message: 'Matching subscription transaction not found.',
      });
    }

    const nextPeriodEnd = dto.currentPeriodEnd
      ? new Date(dto.currentPeriodEnd)
      : sub.currentPeriodEnd ?? undefined;

    await this.prisma.subscription.update({
      where: { id: sub.id },
      data: {
        status: dto.status,
        currentPeriodEnd: nextPeriodEnd,
        cancelledAt:
          dto.status === SubscriptionStatus.CANCELLED ? new Date() : undefined,
      },
    });

    // Gate access ONLY — never delete any Trainer/Sport data!
    await this.syncEntitlementForSubscription(
      sub.ownerUserId,
      dto.tier ?? sub.tier,
      dto.status,
      nextPeriodEnd,
    );

    if (dto.externalEventId) {
      await this.prisma.billingHistory.upsert({
        where: { externalEventId: dto.externalEventId },
        create: {
          ownerUserId: sub.ownerUserId,
          platform,
          eventType: dto.eventType ?? dto.status,
          externalEventId: dto.externalEventId,
        },
        update: {},
      });
    }

    return {
      processed: true,
      subscription_id: sub.id,
      status: dto.status,
      entitlement_active: ACTIVE_SUB_STATUSES.has(dto.status),
    };
  }

  private async syncEntitlementForSubscription(
    ownerUserId: string,
    tier: EntitlementTier,
    status: SubscriptionStatus,
    expiresAt?: Date,
  ) {
    const isActive = ACTIVE_SUB_STATUSES.has(status);
    await this.prisma.entitlement.upsert({
      where: { ownerUserId_tier: { ownerUserId, tier } },
      create: {
        ownerUserId,
        tier,
        isActive,
        expiresAt: expiresAt ?? null,
        source: 'subscription',
      },
      update: {
        isActive,
        expiresAt: expiresAt ?? null,
      },
    });
  }

  private mapProductToTier(productId: string): EntitlementTier {
    const lower = productId.toLowerCase();
    if (lower.includes('trainer')) return EntitlementTier.TRAINER_PACK;
    if (lower.includes('sport')) return EntitlementTier.SPORT_PACK;
    return EntitlementTier.CORE;
  }
}
