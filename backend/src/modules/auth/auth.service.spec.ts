import {
  BadRequestException,
  ForbiddenException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { AccountRole, DevicePlatform, EntitlementTier } from '@prisma/client';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { generateTotpCode } from '../../common/crypto/totp.util';
import { MailerService } from '../../common/mailer/mailer.service';
import { PrismaService } from '../../database/prisma.service';
import { AuthService } from './auth.service';

describe('AuthService (Milestone 1)', () => {
  let authService: AuthService;
  let accounts: Map<string, any>;
  let devices: Map<string, any>;
  let tokens: Map<string, any>;
  let auditEvents: any[];
  let lastEmailChangeToken = '';

  const configValues: Record<string, string> = {
    JWT_ACCESS_SECRET: 'test-access-secret-min-32-characters-long',
    JWT_ACCESS_TTL: '15m',
    JWT_REFRESH_SECRET: 'test-refresh-secret-min-32-characters-long',
    JWT_REFRESH_TTL: '30d',
    TOTP_ENCRYPTION_KEY:
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  };

  beforeEach(() => {
    accounts = new Map();
    devices = new Map();
    tokens = new Map();
    auditEvents = [];

    const prismaMock = {
      account: {
        findUnique: jest.fn(({ where }) => {
          for (const a of accounts.values()) {
            if (
              (where.id && a.id === where.id) ||
              (where.email && a.email === where.email) ||
              (where.appleSubjectId && a.appleSubjectId === where.appleSubjectId)
            ) {
              return Promise.resolve({ ...a });
            }
          }
          return Promise.resolve(null);
        }),
        create: jest.fn(({ data }) => {
          const id = '11111111-1111-4111-8111-111111111111';
          const row = {
            id,
            email: data.email,
            passwordHash: data.passwordHash ?? null,
            emailVerified: data.emailVerified ?? false,
            emailVerifiedAt: data.emailVerifiedAt ?? null,
            appleSubjectId: data.appleSubjectId ?? null,
            authProviders: data.authProviders ?? [],
            firstName: data.firstName ?? '',
            lastName: data.lastName ?? '',
            displayName: data.displayName ?? '',
            avatarMediaId: null,
            role: AccountRole.USER,
            preferences: {},
            notificationPrefs: {},
            totpEnabled: false,
            totpSecretEnc: null,
            recoveryCodesEnc: null,
            failedLoginAttempts: 0,
            lockedUntil: null,
            isDeleted: false,
            recordVersion: 1,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          accounts.set(id, row);
          return Promise.resolve({ ...row });
        }),
        update: jest.fn(({ where, data }) => {
          const row = accounts.get(where.id);
          if (!row) return Promise.resolve(null);
          Object.assign(row, data, { updatedAt: new Date() });
          accounts.set(where.id, row);
          return Promise.resolve({ ...row });
        }),
      },
      trustedDevice: {
        findFirst: jest.fn(({ where, include }) => {
          for (const d of devices.values()) {
            if (where.id && d.id !== where.id) continue;
            if (where.userId && d.userId !== where.userId) continue;
            if (where.isRevoked !== undefined && d.isRevoked !== where.isRevoked)
              continue;
            if (
              where.isTrustedFor2fa !== undefined &&
              d.isTrustedFor2fa !== where.isTrustedFor2fa
            )
              continue;
            return Promise.resolve(
              include?.user ? { ...d, user: accounts.get(d.userId) } : { ...d },
            );
          }
          return Promise.resolve(null);
        }),
        findMany: jest.fn(({ where }) => {
          const res = Array.from(devices.values()).filter(
            (d) =>
              d.userId === where.userId &&
              (where.isRevoked === undefined || d.isRevoked === where.isRevoked),
          );
          return Promise.resolve(res);
        }),
        create: jest.fn(({ data }) => {
          const row = {
            ...data,
            isRevoked: false,
            revokedAt: null,
            createdAt: new Date(),
            updatedAt: new Date(),
          };
          devices.set(row.id, row);
          return Promise.resolve({ ...row });
        }),
        update: jest.fn(({ where, data }) => {
          const row = devices.get(where.id);
          Object.assign(row, data, { updatedAt: new Date() });
          devices.set(where.id, row);
          return Promise.resolve({ ...row });
        }),
        updateMany: jest.fn(({ where, data }) => {
          for (const d of devices.values()) {
            if (where.userId && d.userId !== where.userId) continue;
            if (where.id && typeof where.id === 'string' && d.id !== where.id)
              continue;
            if (where.id?.not && d.id === where.id.not) continue;
            Object.assign(d, data);
          }
          return Promise.resolve({ count: 1 });
        }),
      },
      authToken: {
        create: jest.fn(({ data }) => {
          const row = { id: 'tok-1', ...data, usedAt: null };
          tokens.set(row.tokenHash, row);
          return Promise.resolve(row);
        }),
        findUnique: jest.fn(({ where }) =>
          Promise.resolve(tokens.get(where.tokenHash) ?? null),
        ),
        update: jest.fn(({ where, data }) => {
          for (const t of tokens.values()) {
            if (t.id === where.id) Object.assign(t, data);
          }
          return Promise.resolve({});
        }),
      },
      entitlement: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ tier: EntitlementTier.CORE, expiresAt: null }]),
      },
      subscription: {
        findFirst: jest.fn().mockResolvedValue(null),
      },
      $transaction: jest.fn((ops: Promise<unknown>[]) => Promise.all(ops)),
    } as unknown as PrismaService;

    const configMock = {
      get: (key: string, fallback = '') => configValues[key] ?? fallback,
    } as unknown as ConfigService;

    const auditMock = {
      record: jest.fn((entry) => {
        auditEvents.push(entry);
        return Promise.resolve();
      }),
    } as unknown as AuditService;

    const mailerMock = {
      sendEmailVerification: jest.fn().mockResolvedValue(undefined),
      sendPasswordReset: jest.fn().mockResolvedValue(undefined),
      sendEmailChangeVerification: jest.fn((_email: string, token: string) => {
        lastEmailChangeToken = token;
        return Promise.resolve();
      }),
    } as unknown as MailerService;

    authService = new AuthService(
      prismaMock,
      new JwtService({}),
      configMock,
      auditMock,
      mailerMock,
    );
  });

  it('registers, enforces lockout after 5 wrong logins, and rotates refresh tokens with reuse detection', async () => {
    const reg = await authService.register({
      email: 'Handler@Ulvenik.com',
      password: 'Ulvenik#2026',
      firstName: 'Alex',
      lastName: 'Morgan',
      deviceName: 'Pixel 9',
      platform: DevicePlatform.ANDROID,
    });

    expect(reg.access_token).toBeDefined();
    expect(reg.refresh_token).toBeDefined();
    expect(reg.user.email).toBe('handler@ulvenik.com');
    expect(reg.entitlements).toContain(EntitlementTier.CORE);

    // 5 failed password attempts trigger progressive lockout
    for (let i = 0; i < 5; i++) {
      await expect(
        authService.login({
          email: 'handler@ulvenik.com',
          password: 'WrongPassword#1',
          deviceName: 'Pixel 9',
          platform: DevicePlatform.ANDROID,
        }),
      ).rejects.toThrow(UnauthorizedException);
    }

    await expect(
      authService.login({
        email: 'handler@ulvenik.com',
        password: 'Ulvenik#2026',
        deviceName: 'Pixel 9',
        platform: DevicePlatform.ANDROID,
      }),
    ).rejects.toThrow(ForbiddenException);

    // Refresh token rotates cleanly once
    const refreshed = await authService.refresh({
      refreshToken: reg.refresh_token,
    });
    expect(refreshed.refresh_token).not.toBe(reg.refresh_token);

    // Reusing the old refresh token revokes the device session
    await expect(
      authService.refresh({ refreshToken: reg.refresh_token }),
    ).rejects.toThrow(UnauthorizedException);
    expect(devices.get(reg.device_id).isRevoked).toBe(true);
  });

  it('blocks revoking current device and completes full 2FA TOTP + recovery code lifecycle', async () => {
    const reg = await authService.register({
      email: 'totp@ulvenik.com',
      password: 'Ulvenik#2026',
      deviceName: 'iPhone 16',
      platform: DevicePlatform.IOS,
    });

    const user: AuthenticatedUser = {
      userId: reg.user.id,
      email: reg.user.email,
      role: AccountRole.USER,
      deviceId: reg.device_id,
      entitlements: [EntitlementTier.CORE],
    };

    // Cannot revoke current active device via /devices/:id
    await expect(
      authService.revokeDevice(user, reg.device_id),
    ).rejects.toThrow(BadRequestException);

    // Setup & enable 2FA
    const setup = await authService.setup2fa(user);
    const validCode = generateTotpCode(setup.secret);
    const enabled = await authService.enable2fa(user, { totpCode: validCode });
    expect(enabled.totp_enabled).toBe(true);
    expect(enabled.recovery_codes).toHaveLength(10);

    // Login without 2FA code fails
    await expect(
      authService.login({
        email: 'totp@ulvenik.com',
        password: 'Ulvenik#2026',
        deviceName: 'Web Chrome',
        platform: DevicePlatform.WEB,
      }),
    ).rejects.toThrow(UnauthorizedException);

    // Login with single-use recovery code succeeds and consumes it
    const firstRecovery = enabled.recovery_codes[0];
    const loginOk = await authService.login({
      email: 'totp@ulvenik.com',
      password: 'Ulvenik#2026',
      recoveryCode: firstRecovery,
      deviceName: 'Web Chrome',
      platform: DevicePlatform.WEB,
    });
    expect(loginOk.access_token).toBeDefined();

    // Same recovery code cannot be reused
    await expect(
      authService.login({
        email: 'totp@ulvenik.com',
        password: 'Ulvenik#2026',
        recoveryCode: firstRecovery,
        deviceName: 'Web Chrome',
        platform: DevicePlatform.WEB,
      }),
    ).rejects.toThrow(UnauthorizedException);

    // Disable 2FA with password + TOTP code
    const disabled = await authService.disable2fa(user, {
      currentPassword: 'Ulvenik#2026',
      totpCode: generateTotpCode(setup.secret),
    });
    expect(disabled.totp_enabled).toBe(false);
  });

  it('handles Change Email verification, push token registration, and rejects unconfigured Google Sign-In', async () => {
    const reg = await authService.register({
      email: 'old@ulvenik.com',
      password: 'Ulvenik#2026',
      deviceName: 'Pixel 9',
      platform: DevicePlatform.ANDROID,
    });

    const user: AuthenticatedUser = {
      userId: reg.user.id,
      email: reg.user.email,
      role: AccountRole.USER,
      deviceId: reg.device_id,
      entitlements: [EntitlementTier.CORE],
    };

    const reqChange = await authService.requestEmailChange(user, {
      newEmail: 'new@ulvenik.com',
      currentPassword: 'Ulvenik#2026',
    });
    expect(reqChange.confirmation_sent).toBe(true);
    expect(reqChange.pending_email).toBe('new@ulvenik.com');
    expect(lastEmailChangeToken).toBeTruthy();

    const confirmRes = await authService.confirmEmailChange({
      token: lastEmailChangeToken,
    });
    expect(confirmRes.email_changed).toBe(true);
    expect(confirmRes.email).toBe('new@ulvenik.com');
    expect(accounts.get(reg.user.id).email).toBe('new@ulvenik.com');

    const pushUpdated = await authService.updateCurrentPushToken(user, {
      pushToken: 'fcm-token-xyz-999',
    });
    expect(pushUpdated.updated).toBe(true);
    expect(pushUpdated.push_enabled).toBe(true);
    expect(devices.get(reg.device_id).pushToken).toBe('fcm-token-xyz-999');

    await expect(
      authService.signInWithGoogle({
        idToken: 'header.payload.signature',
        deviceName: 'Web',
        platform: DevicePlatform.WEB,
      }),
    ).rejects.toThrow(BadRequestException);

    await expect(
      authService.signInWithFirebase({
        idToken: 'firebase-id-token-placeholder',
        deviceName: 'Android',
        platform: DevicePlatform.ANDROID,
      }),
    ).rejects.toThrow(BadRequestException);
  });
});
