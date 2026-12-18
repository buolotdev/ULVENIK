import * as crypto from 'crypto';
import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { BillingPlatform, SubscriptionStatus } from '@prisma/client';
import Stripe from 'stripe';

export interface VerifiedPurchaseResult {
  platform: BillingPlatform;
  productId: string;
  originalTransactionId: string;
  status: SubscriptionStatus;
  currentPeriodStart: Date;
  currentPeriodEnd: Date;
  rawMetadata: Record<string, unknown>;
}

/**
 * Authoritative server-side verifier for Apple App Store, Google Play, and Stripe billing
 * (Backend Part 4 pp. 9-10 & Subscription Details p. 18).
 */
@Injectable()
export class StoreVerifierService {
  constructor(private readonly config: ConfigService) {}

  isConfigured(platform: BillingPlatform): boolean {
    if (platform === BillingPlatform.APPLE) {
      return Boolean(
        this.config.get<string>('APPLE_APPSTORE_PRIVATE_KEY', '') &&
          this.config.get<string>('APPLE_APPSTORE_ISSUER_ID', '') &&
          this.config.get<string>('APPLE_APPSTORE_KEY_ID', '') &&
          (this.config.get<string>('APPLE_BUNDLE_ID', '') ||
            this.config.get<string>('APPLE_CLIENT_ID', '')),
      );
    }
    if (platform === BillingPlatform.GOOGLE) {
      return Boolean(
        this.config.get<string>('GOOGLE_PLAY_SERVICE_ACCOUNT', '') &&
          this.config.get<string>('GOOGLE_PLAY_PACKAGE_NAME', ''),
      );
    }
    if (platform === BillingPlatform.WEB) {
      return Boolean(this.config.get<string>('STRIPE_SECRET_KEY', ''));
    }
    return false;
  }

  async verifyPurchase(
    platform: BillingPlatform,
    productId: string,
    receiptOrToken: string,
  ): Promise<VerifiedPurchaseResult> {
    if (!this.isConfigured(platform)) {
      throw new BadRequestException({
        error_code: 'STORE_VERIFIER_NOT_CONFIGURED',
        message: `Server-side ${platform} verification requires client store credentials to be configured.`,
      });
    }

    if (platform === BillingPlatform.WEB) {
      return this.verifyStripeCheckoutOrSub(productId, receiptOrToken);
    }
    if (platform === BillingPlatform.APPLE) {
      return this.verifyAppleTransaction(productId, receiptOrToken);
    }
    if (platform === BillingPlatform.GOOGLE) {
      return this.verifyGooglePurchase(productId, receiptOrToken);
    }

    throw new BadRequestException({
      error_code: 'UNSUPPORTED_BILLING_PLATFORM',
      message: `Unsupported billing platform: ${platform}`,
    });
  }

  /**
   * Fail-closed webhook verification (never accepts unauthenticated webhooks when secret is missing).
   */
  verifyWebhookAuthenticity(
    platform: BillingPlatform,
    signatureOrSecret: string | undefined,
    rawBody?: Buffer,
  ): Record<string, unknown> | null {
    if (platform === BillingPlatform.WEB) {
      const stripeSecret =
        this.config.get<string>('STRIPE_WEBHOOK_SECRET', '') ||
        this.config.get<string>('WEB_WEBHOOK_SECRET', '');
      if (!stripeSecret) {
        throw new ForbiddenException({
          error_code: 'WEBHOOK_VERIFIER_NOT_CONFIGURED',
          message: 'Stripe webhook signing secret is not configured.',
        });
      }
      if (!signatureOrSecret) {
        throw new ForbiddenException({
          error_code: 'WEBHOOK_SIGNATURE_MISSING',
          message: 'Missing webhook signature header.',
        });
      }

      // If Stripe signature header format (t=...,v1=...) & rawBody present, use official Stripe HMAC check
      if (rawBody && signatureOrSecret.includes('t=') && signatureOrSecret.includes('v1=')) {
        const stripe = new Stripe(
          this.config.get<string>('STRIPE_SECRET_KEY', 'sk_dummy_verifier'),
        );
        try {
          const event = stripe.webhooks.constructEvent(
            rawBody,
            signatureOrSecret,
            stripeSecret,
          );
          return event as unknown as Record<string, unknown>;
        } catch {
          throw new ForbiddenException({
            error_code: 'WEBHOOK_SIGNATURE_INVALID',
            message: 'Stripe webhook signature verification failed.',
          });
        }
      }

      // Shared header secret check with constant-time comparison
      if (!this.timingSafeSecretEqual(signatureOrSecret, stripeSecret)) {
        throw new ForbiddenException({
          error_code: 'WEBHOOK_SIGNATURE_INVALID',
          message: 'Invalid web billing webhook signature.',
        });
      }
      return null;
    }

    const expectedSecret = this.config.get<string>(`${platform}_WEBHOOK_SECRET`, '');
    if (!expectedSecret) {
      throw new ForbiddenException({
        error_code: 'WEBHOOK_VERIFIER_NOT_CONFIGURED',
        message: `${platform} webhook verification secret is not configured.`,
      });
    }
    if (!signatureOrSecret || !this.timingSafeSecretEqual(signatureOrSecret, expectedSecret)) {
      throw new ForbiddenException({
        error_code: 'WEBHOOK_SIGNATURE_INVALID',
        message: 'Invalid billing webhook signature.',
      });
    }
    return null;
  }

  async createStripeCheckoutSession(params: {
    userId: string;
    email: string;
    tier: string;
    priceId: string;
    successUrl: string;
    cancelUrl: string;
  }): Promise<{ checkoutSessionId: string; checkoutUrl: string }> {
    const stripeKey = this.config.get<string>('STRIPE_SECRET_KEY', '').trim();
    if (!stripeKey) {
      throw new BadRequestException({
        error_code: 'STRIPE_NOT_CONFIGURED',
        message: 'Stripe billing is not configured yet (missing STRIPE_SECRET_KEY).',
      });
    }
    const stripe = new Stripe(stripeKey);
    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      line_items: [{ price: params.priceId, quantity: 1 }],
      customer_email: params.email,
      client_reference_id: params.userId,
      metadata: {
        ownerUserId: params.userId,
        tier: params.tier,
      },
      subscription_data: {
        metadata: {
          ownerUserId: params.userId,
          tier: params.tier,
        },
      },
      success_url: params.successUrl,
      cancel_url: params.cancelUrl,
    });

    if (!session.url) {
      throw new BadRequestException({
        error_code: 'STRIPE_CHECKOUT_FAILED',
        message: 'Stripe did not return a checkout URL.',
      });
    }
    return {
      checkoutSessionId: session.id,
      checkoutUrl: session.url,
    };
  }

  async retrieveStripeSubscription(subscriptionId: string): Promise<{
    id: string;
    status: SubscriptionStatus;
    currentPeriodEnd?: Date;
    ownerUserId?: string;
    tier?: string;
  } | null> {
    const stripeKey = this.config.get<string>('STRIPE_SECRET_KEY', '').trim();
    if (!stripeKey) return null;
    const stripe = new Stripe(stripeKey);
    try {
      const sub = await stripe.subscriptions.retrieve(subscriptionId);
      const endSec = sub.items?.data?.[0]?.current_period_end;
      return {
        id: sub.id,
        status: this.mapStripeStatus(sub.status),
        currentPeriodEnd: endSec ? new Date(endSec * 1000) : undefined,
        ownerUserId: sub.metadata?.ownerUserId,
        tier: sub.metadata?.tier,
      };
    } catch {
      return null;
    }
  }

  mapStripeStatus(stripeStatus?: string): SubscriptionStatus {
    switch (stripeStatus) {
      case 'trialing':
        return SubscriptionStatus.TRIAL;
      case 'active':
        return SubscriptionStatus.ACTIVE;
      case 'past_due':
      case 'unpaid':
        return SubscriptionStatus.GRACE_PERIOD;
      case 'canceled':
        return SubscriptionStatus.CANCELLED;
      default:
        return SubscriptionStatus.EXPIRED;
    }
  }

  private async verifyStripeCheckoutOrSub(
    productId: string,
    sessionOrSubId: string,
  ): Promise<VerifiedPurchaseResult> {
    const stripeKey = this.config.get<string>('STRIPE_SECRET_KEY', '');
    const stripe = new Stripe(stripeKey);

    try {
      if (sessionOrSubId.startsWith('cs_')) {
        const session = await stripe.checkout.sessions.retrieve(sessionOrSubId, {
          expand: ['subscription'],
        });
        const paid =
          session.payment_status === 'paid' || session.status === 'complete';
        if (!paid) {
          throw new UnauthorizedException({
            error_code: 'STRIPE_PAYMENT_INCOMPLETE',
            message: 'Stripe checkout session has not completed payment.',
          });
        }
        const subObj =
          typeof session.subscription === 'object' && session.subscription !== null
            ? (session.subscription as Stripe.Subscription)
            : null;
        const firstItemPeriodEnd = subObj?.items?.data?.[0]?.current_period_end;
        const periodEnd = firstItemPeriodEnd
          ? new Date(firstItemPeriodEnd * 1000)
          : new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

        return {
          platform: BillingPlatform.WEB,
          productId,
          originalTransactionId: subObj?.id ?? session.id,
          status:
            subObj?.status === 'trialing'
              ? SubscriptionStatus.TRIAL
              : SubscriptionStatus.ACTIVE,
          currentPeriodStart: new Date(),
          currentPeriodEnd: periodEnd,
          rawMetadata: {
            checkout_session_id: session.id,
            customer: session.customer,
            subscription_id: subObj?.id ?? null,
          },
        };
      }

      const subscription = await stripe.subscriptions.retrieve(sessionOrSubId);
      const isOk =
        subscription.status === 'active' || subscription.status === 'trialing';
      if (!isOk) {
        throw new UnauthorizedException({
          error_code: 'STRIPE_SUBSCRIPTION_INACTIVE',
          message: `Stripe subscription status is ${subscription.status}.`,
        });
      }

      const itemEnd = subscription.items?.data?.[0]?.current_period_end;
      const periodStartSec = subscription.items?.data?.[0]?.current_period_start;
      return {
        platform: BillingPlatform.WEB,
        productId,
        originalTransactionId: subscription.id,
        status:
          subscription.status === 'trialing'
            ? SubscriptionStatus.TRIAL
            : SubscriptionStatus.ACTIVE,
        currentPeriodStart: periodStartSec
          ? new Date(periodStartSec * 1000)
          : new Date(),
        currentPeriodEnd: itemEnd
          ? new Date(itemEnd * 1000)
          : new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        rawMetadata: {
          customer: subscription.customer,
          stripe_status: subscription.status,
        },
      };
    } catch (err) {
      if (err instanceof UnauthorizedException || err instanceof BadRequestException) {
        throw err;
      }
      throw new UnauthorizedException({
        error_code: 'STRIPE_VERIFICATION_FAILED',
        message: 'Unable to verify Stripe payment with billing provider.',
      });
    }
  }

  private async verifyAppleTransaction(
    fallbackProductId: string,
    transactionIdOrJws: string,
  ): Promise<VerifiedPurchaseResult> {
    const privateKeyPem = this.config
      .get<string>('APPLE_APPSTORE_PRIVATE_KEY', '')
      .replace(/\\n/g, '\n');
    const issuerId = this.config.get<string>('APPLE_APPSTORE_ISSUER_ID', '');
    const keyId = this.config.get<string>('APPLE_APPSTORE_KEY_ID', '');
    const bundleId =
      this.config.get<string>('APPLE_BUNDLE_ID', '') ||
      this.config.get<string>('APPLE_CLIENT_ID', '');

    const nowSec = Math.floor(Date.now() / 1000);
    const jwtHeader = Buffer.from(
      JSON.stringify({ alg: 'ES256', kid: keyId, typ: 'JWT' }),
    ).toString('base64url');
    const jwtPayload = Buffer.from(
      JSON.stringify({
        iss: issuerId,
        iat: nowSec,
        exp: nowSec + 300,
        aud: 'appstoreconnect-v1',
        bid: bundleId,
      }),
    ).toString('base64url');

    const signingInput = `${jwtHeader}.${jwtPayload}`;
    const signature = crypto
      .sign('sha256', Buffer.from(signingInput), {
        key: privateKeyPem,
        dsaEncoding: 'ieee-p1363',
      })
      .toString('base64url');
    const bearer = `${signingInput}.${signature}`;

    const prodUrl = `https://api.storekit.itunes.apple.com/inApps/v1/transactions/${encodeURIComponent(transactionIdOrJws)}`;
    const sandboxUrl = `https://api.storekit-sandbox.itunes.apple.com/inApps/v1/transactions/${encodeURIComponent(transactionIdOrJws)}`;

    let res = await fetch(prodUrl, {
      headers: { Authorization: `Bearer ${bearer}` },
    });
    if (res.status === 404 || res.status === 400) {
      res = await fetch(sandboxUrl, {
        headers: { Authorization: `Bearer ${bearer}` },
      });
    }

    if (!res.ok) {
      throw new UnauthorizedException({
        error_code: 'APPLE_TRANSACTION_INVALID',
        message: 'App Store transaction verification failed.',
      });
    }

    const body = (await res.json()) as { signedTransactionInfo?: string };
    if (!body.signedTransactionInfo) {
      throw new UnauthorizedException({
        error_code: 'APPLE_RESPONSE_INVALID',
        message: 'Missing signed transaction payload from App Store.',
      });
    }

    const decoded = this.verifyAppleSignedJws(body.signedTransactionInfo);
    const txBundleId = decoded.bundleId as string | undefined;
    if (txBundleId && txBundleId !== bundleId) {
      throw new UnauthorizedException({
        error_code: 'APPLE_BUNDLE_MISMATCH',
        message: 'Transaction bundle identifier does not match application.',
      });
    }

    const expiresMs = Number(decoded.expiresDate ?? Date.now() + 30 * 86400 * 1000);
    const purchaseMs = Number(decoded.purchaseDate ?? Date.now());
    const revoked = Boolean(decoded.revocationDate);

    return {
      platform: BillingPlatform.APPLE,
      productId: String(decoded.productId ?? fallbackProductId),
      originalTransactionId: String(
        decoded.originalTransactionId ?? transactionIdOrJws,
      ),
      status: revoked
        ? SubscriptionStatus.REFUNDED
        : expiresMs < Date.now()
          ? SubscriptionStatus.EXPIRED
          : SubscriptionStatus.ACTIVE,
      currentPeriodStart: new Date(purchaseMs),
      currentPeriodEnd: new Date(expiresMs),
      rawMetadata: decoded,
    };
  }

  private verifyAppleSignedJws(jws: string): Record<string, unknown> {
    const parts = jws.split('.');
    if (parts.length !== 3) {
      throw new UnauthorizedException({
        error_code: 'APPLE_JWS_INVALID',
        message: 'Malformed Apple signed transaction JWS.',
      });
    }
    const header = JSON.parse(
      Buffer.from(parts[0], 'base64url').toString('utf8'),
    ) as { x5c?: string[]; alg?: string };
    if (!header.x5c || header.x5c.length === 0) {
      throw new UnauthorizedException({
        error_code: 'APPLE_JWS_NO_CERT',
        message: 'Apple JWS missing x5c certificate chain.',
      });
    }

    const leafDer = Buffer.from(header.x5c[0], 'base64');
    const leafCert = new crypto.X509Certificate(leafDer);
    for (let i = 0; i < header.x5c.length - 1; i++) {
      const child = new crypto.X509Certificate(Buffer.from(header.x5c[i], 'base64'));
      const parent = new crypto.X509Certificate(
        Buffer.from(header.x5c[i + 1], 'base64'),
      );
      if (!child.verify(parent.publicKey)) {
        throw new UnauthorizedException({
          error_code: 'APPLE_CERT_CHAIN_INVALID',
          message: 'Apple certificate chain verification failed.',
        });
      }
    }

    const signingInput = Buffer.from(`${parts[0]}.${parts[1]}`, 'utf8');
    const signature = Buffer.from(parts[2], 'base64url');
    const ok = crypto.verify(
      'sha256',
      signingInput,
      { key: leafCert.publicKey, dsaEncoding: 'ieee-p1363' },
      signature,
    );
    if (!ok) {
      throw new UnauthorizedException({
        error_code: 'APPLE_JWS_SIGNATURE_INVALID',
        message: 'Apple JWS signature verification failed.',
      });
    }

    return JSON.parse(
      Buffer.from(parts[1], 'base64url').toString('utf8'),
    ) as Record<string, unknown>;
  }

  private async verifyGooglePurchase(
    productId: string,
    purchaseToken: string,
  ): Promise<VerifiedPurchaseResult> {
    const rawCreds = this.config.get<string>('GOOGLE_PLAY_SERVICE_ACCOUNT', '');
    const packageName = this.config.get<string>('GOOGLE_PLAY_PACKAGE_NAME', '');
    const sa = JSON.parse(rawCreds) as {
      client_email: string;
      private_key: string;
      token_uri?: string;
    };

    const nowSec = Math.floor(Date.now() / 1000);
    const jwtHeader = Buffer.from(
      JSON.stringify({ alg: 'RS256', typ: 'JWT' }),
    ).toString('base64url');
    const jwtClaims = Buffer.from(
      JSON.stringify({
        iss: sa.client_email,
        scope: 'https://www.googleapis.com/auth/androidpublisher',
        aud: sa.token_uri ?? 'https://oauth2.googleapis.com/token',
        iat: nowSec,
        exp: nowSec + 3600,
      }),
    ).toString('base64url');

    const assertionInput = `${jwtHeader}.${jwtClaims}`;
    const assertionSig = crypto
      .sign('RSA-SHA256', Buffer.from(assertionInput), sa.private_key)
      .toString('base64url');

    const tokenRes = await fetch(
      sa.token_uri ?? 'https://oauth2.googleapis.com/token',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
          assertion: `${assertionInput}.${assertionSig}`,
        }),
      },
    );

    if (!tokenRes.ok) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_AUTH_FAILED',
        message: 'Unable to authenticate with Google Play Developer API.',
      });
    }

    const tokenJson = (await tokenRes.json()) as { access_token: string };
    const subUrl = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(packageName)}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`;
    const subRes = await fetch(subUrl, {
      headers: { Authorization: `Bearer ${tokenJson.access_token}` },
    });

    if (!subRes.ok) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_PURCHASE_INVALID',
        message: 'Google Play subscription verification failed.',
      });
    }

    const subJson = (await subRes.json()) as {
      subscriptionState?: string;
      latestOrderId?: string;
      lineItems?: Array<{ productId?: string; expiryTime?: string }>;
    };

    const line = subJson.lineItems?.[0];
    const expiry = line?.expiryTime
      ? new Date(line.expiryTime)
      : new Date(Date.now() + 30 * 86400 * 1000);
    const state = subJson.subscriptionState ?? '';
    const status =
      state === 'SUBSCRIPTION_STATE_ACTIVE'
        ? SubscriptionStatus.ACTIVE
        : state === 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD'
          ? SubscriptionStatus.GRACE_PERIOD
          : state === 'SUBSCRIPTION_STATE_ON_HOLD'
            ? SubscriptionStatus.PAYMENT_FAILED
            : state === 'SUBSCRIPTION_STATE_CANCELED'
              ? SubscriptionStatus.CANCELLED
              : SubscriptionStatus.EXPIRED;

    return {
      platform: BillingPlatform.GOOGLE,
      productId: line?.productId ?? productId,
      originalTransactionId: subJson.latestOrderId ?? purchaseToken,
      status,
      currentPeriodStart: new Date(),
      currentPeriodEnd: expiry,
      rawMetadata: subJson as unknown as Record<string, unknown>,
    };
  }

  private timingSafeSecretEqual(provided: string, expected: string): boolean {
    const a = Buffer.from(provided, 'utf8');
    const b = Buffer.from(expected, 'utf8');
    return a.length === b.length && crypto.timingSafeEqual(a, b);
  }
}
