import * as crypto from 'crypto';
import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  AccountRole,
  BillingPlatform,
  EntitlementTier,
  SubscriptionStatus,
} from '@prisma/client';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { sha256Hex } from '../../common/crypto/password.util';
import { PrismaService } from '../../database/prisma.service';
import { StoreVerifierService } from './store-verifier.service';
import { SubscriptionsService } from './subscriptions.service';

describe('SubscriptionsService (Milestone 5)', () => {
  const user: AuthenticatedUser = {
    userId: 'aaaa1111-1111-4111-8111-111111111111',
    email: 'handler@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd1111-1111-4111-8111-111111111111',
    entitlements: [EntitlementTier.CORE],
  };

  it('refuses unverified receipt activation when store credentials are not configured', async () => {
    const service = new SubscriptionsService(
      {} as PrismaService,
      { get: () => '' } as unknown as ConfigService,
      { record: jest.fn() } as unknown as AuditService,
    );

    await expect(
      service.verifyPurchaseReceipt(user, {
        platform: BillingPlatform.APPLE,
        productId: 'com.ulvenik.trainer_pack.monthly',
        receiptOrToken: 'fake-client-receipt-123456',
      }),
    ).rejects.toThrow(BadRequestException);
  });

  it('redeems valid promo code and disables entitlement on expiry webhook WITHOUT deleting user data', async () => {
    const entitlements = new Map<string, any>();
    const subscriptions = new Map<string, any>([
      [
        'tx-apple-1',
        {
          id: 'sub-1',
          ownerUserId: user.userId,
          platform: BillingPlatform.APPLE,
          tier: EntitlementTier.TRAINER_PACK,
          status: SubscriptionStatus.ACTIVE,
          originalTransactionId: 'tx-apple-1',
          currentPeriodEnd: new Date(Date.now() + 86400000),
        },
      ],
    ]);

    const promoHash = sha256Hex('ULVENIK-VIP-2026');
    const prismaMock = {
      redeemCode: {
        findUnique: jest.fn(({ where }) =>
          Promise.resolve(
            where.codeHash === promoHash
              ? {
                  id: 'promo-1',
                  codeHash: promoHash,
                  tier: EntitlementTier.SPORT_PACK,
                  durationDays: 30,
                  maxUses: 5,
                  usedCount: 0,
                  isActive: true,
                  expiresAt: null,
                }
              : null,
          ),
        ),
        update: jest.fn().mockResolvedValue({}),
      },
      entitlement: {
        upsert: jest.fn(({ where, create, update }) => {
          const key = `${where.ownerUserId_tier.ownerUserId}:${where.ownerUserId_tier.tier}`;
          const prev = entitlements.get(key);
          const next = prev ? { ...prev, ...update } : { ...create };
          entitlements.set(key, next);
          return Promise.resolve(next);
        }),
      },
      subscription: {
        findUnique: jest.fn(({ where }) =>
          Promise.resolve(subscriptions.get(where.originalTransactionId) ?? null),
        ),
        update: jest.fn(({ data }) => Promise.resolve(data)),
      },
      billingHistory: {
        upsert: jest.fn().mockResolvedValue({}),
      },
      $transaction: jest.fn((ops: Promise<unknown>[]) => Promise.all(ops)),
    } as unknown as PrismaService;

    const configMock = {
      get: (key: string, fallback = '') =>
        key === 'APPLE_WEBHOOK_SECRET' ? 'apple-secret-xyz' : fallback,
    } as unknown as ConfigService;

    const service = new SubscriptionsService(
      prismaMock,
      configMock,
      { record: jest.fn() } as unknown as AuditService,
    );

    // 1. Valid promo code activates SPORT_PACK entitlement
    const redeemed = await service.redeemPromoCode(user, {
      code: 'ulvenik-vip-2026',
    });
    expect(redeemed.redeemed).toBe(true);
    expect(redeemed.tier).toBe(EntitlementTier.SPORT_PACK);
    expect(
      entitlements.get(`${user.userId}:${EntitlementTier.SPORT_PACK}`).isActive,
    ).toBe(true);

    // 2. Webhook with wrong signature is rejected
    await expect(
      service.handleWebhook(BillingPlatform.APPLE, 'wrong-secret', {
        originalTransactionId: 'tx-apple-1',
        status: SubscriptionStatus.EXPIRED,
      }),
    ).rejects.toThrow(ForbiddenException);

    // 3. Valid expiry webhook sets TRAINER_PACK isActive=false ONLY (never deletes trainer data)
    const hookRes = await service.handleWebhook(
      BillingPlatform.APPLE,
      'apple-secret-xyz',
      {
        originalTransactionId: 'tx-apple-1',
        status: SubscriptionStatus.EXPIRED,
        externalEventId: 'evt-1',
      },
    );
    expect(hookRes.processed).toBe(true);
    expect(hookRes.entitlement_active).toBe(false);
    expect(
      entitlements.get(`${user.userId}:${EntitlementTier.TRAINER_PACK}`).isActive,
    ).toBe(false);
  });

  it('fails closed on missing webhook secret and verifies Stripe HMAC signatures', () => {
    const unconfiguredVerifier = new StoreVerifierService({
      get: (_k: string, fallback = '') => fallback,
    } as unknown as ConfigService);

    expect(() =>
      unconfiguredVerifier.verifyWebhookAuthenticity(
        BillingPlatform.WEB,
        't=123,v1=abc',
        Buffer.from('{}'),
      ),
    ).toThrow(ForbiddenException);

    const stripeSecret = 'whsec_test_signing_secret_2026';
    const configuredVerifier = new StoreVerifierService({
      get: (k: string, fallback = '') =>
        k === 'STRIPE_WEBHOOK_SECRET' ? stripeSecret : fallback,
    } as unknown as ConfigService);

    const payloadBuf = Buffer.from(
      JSON.stringify({
        id: 'evt_stripe_1',
        type: 'customer.subscription.updated',
        data: { object: { id: 'sub_123', status: 'active' } },
      }),
      'utf8',
    );
    const ts = Math.floor(Date.now() / 1000);
    const sigHex = crypto
      .createHmac('sha256', stripeSecret)
      .update(`${ts}.${payloadBuf.toString('utf8')}`)
      .digest('hex');

    const event = configuredVerifier.verifyWebhookAuthenticity(
      BillingPlatform.WEB,
      `t=${ts},v1=${sigHex}`,
      payloadBuf,
    );
    expect(event?.id).toBe('evt_stripe_1');

    expect(() =>
      configuredVerifier.verifyWebhookAuthenticity(
        BillingPlatform.WEB,
        `t=${ts},v1=deadbeef`,
        payloadBuf,
      ),
    ).toThrow(ForbiddenException);
  });

  it('processes real Stripe checkout.session.completed and customer.subscription.deleted webhook events', async () => {
    const subs = new Map<string, any>();
    const entitlements = new Map<string, any>();
    const history = new Map<string, any>();

    const prismaMock = {
      subscription: {
        findUnique: jest.fn(({ where }) =>
          Promise.resolve(subs.get(where.originalTransactionId) ?? null),
        ),
        upsert: jest.fn(({ where, create, update }) => {
          const prev = subs.get(where.originalTransactionId);
          const next = prev ? { ...prev, ...update } : { id: 'sub-stripe-1', ...create };
          subs.set(where.originalTransactionId, next);
          return Promise.resolve(next);
        }),
        update: jest.fn(({ where, data }) => {
          for (const s of subs.values()) {
            if (s.id === where.id) Object.assign(s, data);
          }
          return Promise.resolve(data);
        }),
      },
      entitlement: {
        upsert: jest.fn(({ where, create, update }) => {
          const key = `${where.ownerUserId_tier.ownerUserId}:${where.ownerUserId_tier.tier}`;
          const prev = entitlements.get(key);
          const next = prev ? { ...prev, ...update } : { ...create };
          entitlements.set(key, next);
          return Promise.resolve(next);
        }),
      },
      billingHistory: {
        upsert: jest.fn(({ where, create }) => {
          history.set(where.externalEventId, create);
          return Promise.resolve(create);
        }),
      },
    } as unknown as PrismaService;

    const stripeSecret = 'whsec_test_real_events_2026';
    const service = new SubscriptionsService(
      prismaMock,
      {
        get: (k: string, fallback = '') =>
          k === 'STRIPE_WEBHOOK_SECRET' ? stripeSecret : fallback,
      } as unknown as ConfigService,
      { record: jest.fn() } as unknown as AuditService,
    );

    const sign = (body: Record<string, unknown>) => {
      const buf = Buffer.from(JSON.stringify(body), 'utf8');
      const ts = Math.floor(Date.now() / 1000);
      const sig = crypto
        .createHmac('sha256', stripeSecret)
        .update(`${ts}.${buf.toString('utf8')}`)
        .digest('hex');
      return { buf, header: `t=${ts},v1=${sig}` };
    };

    const checkoutEvt = sign({
      id: 'evt_checkout_1',
      type: 'checkout.session.completed',
      data: {
        object: {
          id: 'cs_test_1',
          subscription: 'sub_live_99',
          client_reference_id: user.userId,
          metadata: { ownerUserId: user.userId, tier: EntitlementTier.TRAINER_PACK },
        },
      },
    });
    const res1 = (await service.handleStripeWebhook(checkoutEvt.header, checkoutEvt.buf)) as {
      processed: boolean;
      entitlement_active?: boolean;
    };
    expect(res1.processed).toBe(true);
    expect(res1.entitlement_active).toBe(true);
    expect(
      entitlements.get(`${user.userId}:${EntitlementTier.TRAINER_PACK}`).isActive,
    ).toBe(true);

    const cancelEvt = sign({
      id: 'evt_cancel_1',
      type: 'customer.subscription.deleted',
      data: {
        object: {
          id: 'sub_live_99',
          status: 'canceled',
          metadata: { ownerUserId: user.userId, tier: EntitlementTier.TRAINER_PACK },
        },
      },
    });
    const res2 = (await service.handleStripeWebhook(cancelEvt.header, cancelEvt.buf)) as {
      processed: boolean;
      entitlement_active?: boolean;
    };
    expect(res2.processed).toBe(true);
    expect(res2.entitlement_active).toBe(false);
    expect(
      entitlements.get(`${user.userId}:${EntitlementTier.TRAINER_PACK}`).isActive,
    ).toBe(false);
  });
});
