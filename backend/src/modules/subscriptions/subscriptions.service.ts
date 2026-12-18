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
  CreateStripeCheckoutDto,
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

  async createStripeCheckout(
    user: AuthenticatedUser,
    dto: CreateStripeCheckoutDto,
  ) {
    const envPrice =
      dto.tier === EntitlementTier.TRAINER_PACK
        ? this.config.get<string>('STRIPE_PRICE_TRAINER_PACK', '').trim()
        : this.config.get<string>('STRIPE_PRICE_SPORT_PACK', '').trim();
    const priceId = dto.priceId?.trim() || envPrice;

    if (!priceId) {
      throw new BadRequestException({
        error_code: 'STRIPE_PRICE_NOT_CONFIGURED',
        message: `No Stripe Price ID configured for ${dto.tier}. Pass priceId or set STRIPE_PRICE_${dto.tier}.`,
      });
    }

    const session = await this.storeVerifier.createStripeCheckoutSession({
      userId: user.userId,
      email: user.email,
      tier: dto.tier,
      priceId,
      successUrl: dto.successUrl,
      cancelUrl: dto.cancelUrl,
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'STRIPE_CHECKOUT_CREATED',
      resourceType: 'subscription',
      metadata: { tier: dto.tier, checkout_session_id: session.checkoutSessionId },
    });

    return {
      checkout_session_id: session.checkoutSessionId,
      checkout_url: session.checkoutUrl,
      tier: dto.tier,
    };
  }

  /**
   * Handles live Stripe Event webhooks (`checkout.session.completed`, `customer.subscription.*`, `invoice.payment_failed`).
   */
  async handleStripeWebhook(
    signatureHeader: string | undefined,
    rawBody?: Buffer,
    fallbackBody?: Record<string, unknown>,
  ) {
    const verifiedEvent = this.storeVerifier.verifyWebhookAuthenticity(
      BillingPlatform.WEB,
      signatureHeader,
      rawBody,
    );

    const payload =
      verifiedEvent ??
      (rawBody
        ? (JSON.parse(rawBody.toString('utf8')) as Record<string, unknown>)
        : fallbackBody ?? {});

    // Backwards-compatible internal DTO format if sent with shared secret header
    if (
      typeof payload.originalTransactionId === 'string' &&
      typeof payload.status === 'string' &&
      !payload.type
    ) {
      return this.applyNormalizedWebhook({
        platform: BillingPlatform.WEB,
        originalTransactionId: payload.originalTransactionId,
        status: payload.status as SubscriptionStatus,
        tier: payload.tier as EntitlementTier | undefined,
        currentPeriodEnd:
          typeof payload.currentPeriodEnd === 'string'
            ? payload.currentPeriodEnd
            : undefined,
        eventType:
          typeof payload.eventType === 'string' ? payload.eventType : undefined,
        externalEventId:
          typeof payload.externalEventId === 'string'
            ? payload.externalEventId
            : undefined,
      });
    }

    const eventType = String(payload.type ?? '');
    const eventId = typeof payload.id === 'string' ? payload.id : undefined;
    const dataObj = (
      typeof payload.data === 'object' &&
      payload.data !== null &&
      'object' in payload.data
        ? (payload.data as { object: Record<string, unknown> }).object
        : {}
    );

    if (eventType === 'checkout.session.completed') {
      const subId =
        typeof dataObj.subscription === 'string'
          ? dataObj.subscription
          : typeof (dataObj.subscription as { id?: string } | undefined)?.id ===
              'string'
            ? (dataObj.subscription as { id: string }).id
            : String(dataObj.id ?? '');
      const meta = (dataObj.metadata as Record<string, string> | undefined) ?? {};
      const ownerUserId =
        meta.ownerUserId ||
        (typeof dataObj.client_reference_id === 'string'
          ? dataObj.client_reference_id
          : '');
      const tier = this.parseTierString(meta.tier);

      if (!ownerUserId || !subId) {
        return { processed: true, ignored: true, reason: 'missing_metadata' };
      }

      const liveSub = await this.storeVerifier.retrieveStripeSubscription(subId);
      const status = liveSub?.status ?? SubscriptionStatus.ACTIVE;
      const periodEnd =
        liveSub?.currentPeriodEnd ?? new Date(Date.now() + 30 * 24 * 60 * 60_000);

      const sub = await this.prisma.subscription.upsert({
        where: { originalTransactionId: subId },
        create: {
          ownerUserId,
          platform: BillingPlatform.WEB,
          productId: tier,
          tier,
          status,
          originalTransactionId: subId,
          latestReceiptMetadata: {
            checkout_session_id: dataObj.id ?? null,
            customer: dataObj.customer ?? null,
          } as Prisma.InputJsonValue,
          currentPeriodStart: new Date(),
          currentPeriodEnd: periodEnd,
        },
        update: {
          status,
          currentPeriodEnd: periodEnd,
        },
      });

      await this.syncEntitlementForSubscription(
        ownerUserId,
        tier,
        status,
        periodEnd,
      );

      if (eventId) {
        await this.prisma.billingHistory.upsert({
          where: { externalEventId: eventId },
          create: {
            ownerUserId,
            platform: BillingPlatform.WEB,
            eventType,
            externalEventId: eventId,
          },
          update: {},
        });
      }

      return {
        processed: true,
        subscription_id: sub.id,
        status,
        entitlement_active: ACTIVE_SUB_STATUSES.has(status),
      };
    }

    if (
      eventType === 'customer.subscription.created' ||
      eventType === 'customer.subscription.updated' ||
      eventType === 'customer.subscription.deleted'
    ) {
      const subId = String(dataObj.id ?? '');
      if (!subId) return { processed: true, ignored: true };

      const status = this.storeVerifier.mapStripeStatus(
        typeof dataObj.status === 'string' ? dataObj.status : undefined,
      );
      const meta = (dataObj.metadata as Record<string, string> | undefined) ?? {};
      const items = (
        dataObj.items as
          | { data?: Array<{ current_period_end?: number }> }
          | undefined
      )?.data;
      const periodEndSec =
        items?.[0]?.current_period_end ??
        (typeof dataObj.current_period_end === 'number'
          ? dataObj.current_period_end
          : undefined);
      const periodEndIso = periodEndSec
        ? new Date(periodEndSec * 1000).toISOString()
        : undefined;

      const existing = await this.prisma.subscription.findUnique({
        where: { originalTransactionId: subId },
      });
      if (!existing) {
        if (!meta.ownerUserId) {
          return { processed: true, ignored: true, reason: 'subscription_not_found' };
        }
        const tier = this.parseTierString(meta.tier);
        const periodEnd = periodEndIso ? new Date(periodEndIso) : undefined;
        const created = await this.prisma.subscription.upsert({
          where: { originalTransactionId: subId },
          create: {
            ownerUserId: meta.ownerUserId,
            platform: BillingPlatform.WEB,
            productId: tier,
            tier,
            status,
            originalTransactionId: subId,
            latestReceiptMetadata: {} as Prisma.InputJsonValue,
            currentPeriodStart: new Date(),
            currentPeriodEnd: periodEnd,
          },
          update: { status, currentPeriodEnd: periodEnd },
        });
        await this.syncEntitlementForSubscription(
          meta.ownerUserId,
          tier,
          status,
          periodEnd,
        );
        return {
          processed: true,
          subscription_id: created.id,
          status,
          entitlement_active: ACTIVE_SUB_STATUSES.has(status),
        };
      }

      return this.applyNormalizedWebhook({
        platform: BillingPlatform.WEB,
        originalTransactionId: subId,
        status,
        tier: meta.tier ? this.parseTierString(meta.tier) : existing.tier,
        currentPeriodEnd: periodEndIso,
        eventType,
        externalEventId: eventId,
      });
    }

    if (eventType === 'invoice.payment_failed') {
      const subId =
        typeof dataObj.subscription === 'string' ? dataObj.subscription : '';
      if (!subId) return { processed: true, ignored: true };
      const existing = await this.prisma.subscription.findUnique({
        where: { originalTransactionId: subId },
      });
      if (!existing) return { processed: true, ignored: true };

      return this.applyNormalizedWebhook({
        platform: BillingPlatform.WEB,
        originalTransactionId: subId,
        status: SubscriptionStatus.GRACE_PERIOD,
        tier: existing.tier,
        eventType,
        externalEventId: eventId,
      });
    }

    return { processed: true, ignored: true, event_type: eventType };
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

    return this.applyNormalizedWebhook({
      platform,
      originalTransactionId: dto.originalTransactionId,
      status: dto.status,
      tier: dto.tier,
      currentPeriodEnd: dto.currentPeriodEnd,
      eventType: dto.eventType,
      externalEventId: dto.externalEventId,
    });
  }

  private async applyNormalizedWebhook(input: {
    platform: BillingPlatform;
    originalTransactionId: string;
    status: SubscriptionStatus;
    tier?: EntitlementTier;
    currentPeriodEnd?: string;
    eventType?: string;
    externalEventId?: string;
  }) {
    const sub = await this.prisma.subscription.findUnique({
      where: { originalTransactionId: input.originalTransactionId },
    });
    if (!sub) {
      throw new NotFoundException({
        error_code: 'SUBSCRIPTION_NOT_FOUND',
        message: 'Matching subscription transaction not found.',
      });
    }

    const nextPeriodEnd = input.currentPeriodEnd
      ? new Date(input.currentPeriodEnd)
      : sub.currentPeriodEnd ?? undefined;

    await this.prisma.subscription.update({
      where: { id: sub.id },
      data: {
        status: input.status,
        currentPeriodEnd: nextPeriodEnd,
        cancelledAt:
          input.status === SubscriptionStatus.CANCELLED ? new Date() : undefined,
      },
    });

    // Gate access ONLY — never delete any Trainer/Sport data!
    await this.syncEntitlementForSubscription(
      sub.ownerUserId,
      input.tier ?? sub.tier,
      input.status,
      nextPeriodEnd,
    );

    if (input.externalEventId) {
      await this.prisma.billingHistory.upsert({
        where: { externalEventId: input.externalEventId },
        create: {
          ownerUserId: sub.ownerUserId,
          platform: input.platform,
          eventType: input.eventType ?? input.status,
          externalEventId: input.externalEventId,
        },
        update: {},
      });
    }

    return {
      processed: true,
      subscription_id: sub.id,
      status: input.status,
      entitlement_active: ACTIVE_SUB_STATUSES.has(input.status),
    };
  }

  private parseTierString(raw?: string): EntitlementTier {
    if (raw === EntitlementTier.SPORT_PACK) return EntitlementTier.SPORT_PACK;
    if (raw === EntitlementTier.TRAINER_PACK) return EntitlementTier.TRAINER_PACK;
    return this.mapProductToTier(raw ?? '');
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
