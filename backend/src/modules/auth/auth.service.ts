import * as crypto from 'crypto';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import {
  Account,
  AccountRole,
  AuthTokenPurpose,
  EntitlementTier,
  Prisma,
} from '@prisma/client';
import { v4 as uuidv4 } from 'uuid';
import { AuditService } from '../../common/audit/audit.service';
import {
  AuthenticatedUser,
  JwtAccessPayload,
  JwtRefreshPayload,
} from '../../common/auth/auth.types';
import {
  decryptAtRest,
  encryptAtRest,
  generateOpaqueToken,
  hashPassword,
  sha256Hex,
  validatePasswordStrength,
  verifyPassword,
} from '../../common/crypto/password.util';
import {
  buildOtpAuthUri,
  generateRecoveryCodes,
  generateTotpSecret,
  verifyTotpCode,
} from '../../common/crypto/totp.util';
import { MailerService } from '../../common/mailer/mailer.service';
import { verifyFirebaseIdToken } from '../../config/firebase-admin.util';
import { PrismaService } from '../../database/prisma.service';
import {
  AppleSignInDto,
  ChangeEmailRequestDto,
  ChangePasswordDto,
  ConfirmEmailChangeDto,
  DeviceMetadataDto,
  Disable2faDto,
  Enable2faDto,
  FirebaseSignInDto,
  ForgotPasswordDto,
  GoogleSignInDto,
  LoginDto,
  RefreshTokenDto,
  RegenerateRecoveryCodesDto,
  RegisterDto,
  ResetPasswordDto,
  UpdatePushTokenDto,
  VerifyEmailDto,
} from './dto/auth.dto';

const MAX_FAILED_LOGIN_ATTEMPTS = 5;
const LOCKOUT_DURATION_MS = 15 * 60 * 1000; // 15 minutes
const EMAIL_VERIFY_TTL_MS = 24 * 60 * 60 * 1000; // 24 hours
const PASSWORD_RESET_TTL_MS = 60 * 60 * 1000; // 1 hour

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly audit: AuditService,
    private readonly mailer: MailerService,
  ) {}

  // ============================================================================
  // REGISTRATION & EMAIL LOGIN
  // ============================================================================

  async register(dto: RegisterDto, ipAddress?: string) {
    const email = dto.email.trim().toLowerCase();
    const strengthError = validatePasswordStrength(dto.password);
    if (strengthError) {
      throw new BadRequestException({
        error_code: 'WEAK_PASSWORD',
        message: strengthError,
      });
    }

    const existing = await this.prisma.account.findUnique({ where: { email } });
    if (existing) {
      throw new ConflictException({
        error_code: 'EMAIL_ALREADY_REGISTERED',
        message: 'An account with this email address already exists.',
      });
    }

    const passwordHash = await hashPassword(dto.password);
    const displayName =
      dto.displayName?.trim() ||
      [dto.firstName?.trim(), dto.lastName?.trim()].filter(Boolean).join(' ');

    const account = await this.prisma.account.create({
      data: {
        email,
        passwordHash,
        firstName: dto.firstName?.trim() ?? '',
        lastName: dto.lastName?.trim() ?? '',
        displayName,
        authProviders: ['email'],
        passwordChangedAt: new Date(),
        lastLoginAt: new Date(),
        entitlements: {
          create: {
            tier: EntitlementTier.CORE,
            isActive: true,
            source: 'default',
          },
        },
      },
    });

    const rawVerifyToken = await this.issueAuthToken(
      account.id,
      AuthTokenPurpose.EMAIL_VERIFICATION,
      EMAIL_VERIFY_TTL_MS,
    );
    await this.mailer.sendEmailVerification(account.email, rawVerifyToken);

    const session = await this.createOrRotateDeviceSession(account, dto);

    await this.audit.record({
      actorUserId: account.id,
      actorRole: account.role,
      action: 'AUTH_REGISTER',
      resourceType: 'account',
      resourceId: account.id,
      deviceId: session.device_id,
      ipAddress,
      metadata: { platform: dto.platform },
    });

    return session;
  }

  async login(dto: LoginDto, ipAddress?: string) {
    const email = dto.email.trim().toLowerCase();
    const account = await this.prisma.account.findUnique({ where: { email } });

    if (!account || account.isDeleted || !account.passwordHash) {
      throw new UnauthorizedException({
        error_code: 'INVALID_CREDENTIALS',
        message: 'Invalid email or password.',
      });
    }

    if (account.lockedUntil && account.lockedUntil > new Date()) {
      throw new ForbiddenException({
        error_code: 'ACCOUNT_TEMPORARILY_LOCKED',
        message:
          'Too many failed sign-in attempts. Please try again in a few minutes.',
      });
    }

    const passwordMatches = await verifyPassword(
      dto.password,
      account.passwordHash,
    );
    if (!passwordMatches) {
      const nextFailures = account.failedLoginAttempts + 1;
      const shouldLock = nextFailures >= MAX_FAILED_LOGIN_ATTEMPTS;

      await this.prisma.account.update({
        where: { id: account.id },
        data: {
          failedLoginAttempts: nextFailures,
          lockedUntil: shouldLock
            ? new Date(Date.now() + LOCKOUT_DURATION_MS)
            : null,
        },
      });

      await this.audit.record({
        actorUserId: account.id,
        actorRole: account.role,
        action: shouldLock ? 'AUTH_LOGIN_LOCKED' : 'AUTH_LOGIN_FAILED',
        resourceType: 'account',
        resourceId: account.id,
        ipAddress,
        metadata: { attempts: nextFailures },
      });

      throw new UnauthorizedException({
        error_code: 'INVALID_CREDENTIALS',
        message: 'Invalid email or password.',
      });
    }

    // 2FA TOTP check when enabled (supports trusted-device bypass)
    if (account.totpEnabled) {
      const trustedBypass = dto.deviceId
        ? await this.prisma.trustedDevice.findFirst({
            where: {
              id: dto.deviceId,
              userId: account.id,
              isRevoked: false,
              isTrustedFor2fa: true,
            },
          })
        : null;

      if (!trustedBypass) {
        const verified2fa = await this.verifySecondFactor(
          account,
          dto.totpCode,
          dto.recoveryCode,
        );
        if (!verified2fa) {
          throw new UnauthorizedException({
            error_code: 'TWO_FACTOR_REQUIRED',
            message:
              'Two-factor authentication code or recovery code is required.',
          });
        }
      }
    }

    const updatedAccount = await this.prisma.account.update({
      where: { id: account.id },
      data: {
        failedLoginAttempts: 0,
        lockedUntil: null,
        lastLoginAt: new Date(),
      },
    });

    const session = await this.createOrRotateDeviceSession(
      updatedAccount,
      dto,
      Boolean(dto.trustDevice),
    );

    await this.audit.record({
      actorUserId: account.id,
      actorRole: account.role,
      action: 'AUTH_LOGIN_SUCCESS',
      resourceType: 'account',
      resourceId: account.id,
      deviceId: session.device_id,
      ipAddress,
      metadata: { platform: dto.platform },
    });

    return session;
  }

  // ============================================================================
  // SIGN IN WITH APPLE (JWKS VERIFICATION)
  // ============================================================================

  async signInWithApple(dto: AppleSignInDto, ipAddress?: string) {
    const claims = await this.verifyAppleIdentityToken(dto.identityToken);
    const appleSub = claims.sub;
    const email = claims.email?.trim().toLowerCase();

    let account = await this.prisma.account.findUnique({
      where: { appleSubjectId: appleSub },
    });

    if (!account && email) {
      account = await this.prisma.account.findUnique({ where: { email } });
      if (account) {
        const providers = Array.isArray(account.authProviders)
          ? Array.from(new Set([...(account.authProviders as string[]), 'apple']))
          : ['apple'];
        account = await this.prisma.account.update({
          where: { id: account.id },
          data: {
            appleSubjectId: appleSub,
            emailVerified: true,
            emailVerifiedAt: account.emailVerifiedAt ?? new Date(),
            authProviders: providers,
            lastLoginAt: new Date(),
          },
        });
      }
    }

    if (!account) {
      if (!email) {
        throw new BadRequestException({
          error_code: 'APPLE_EMAIL_REQUIRED',
          message: 'Apple identity token did not include an email address.',
        });
      }
      const displayName = [dto.firstName?.trim(), dto.lastName?.trim()]
        .filter(Boolean)
        .join(' ');
      account = await this.prisma.account.create({
        data: {
          email,
          appleSubjectId: appleSub,
          emailVerified: true,
          emailVerifiedAt: new Date(),
          authProviders: ['apple'],
          firstName: dto.firstName?.trim() ?? '',
          lastName: dto.lastName?.trim() ?? '',
          displayName,
          lastLoginAt: new Date(),
          entitlements: {
            create: {
              tier: EntitlementTier.CORE,
              isActive: true,
              source: 'default',
            },
          },
        },
      });
    } else if (account.isDeleted) {
      throw new ForbiddenException({
        error_code: 'ACCOUNT_DELETED',
        message: 'This account is scheduled for deletion.',
      });
    }

    const session = await this.createOrRotateDeviceSession(account, dto);

    await this.audit.record({
      actorUserId: account.id,
      actorRole: account.role,
      action: 'AUTH_APPLE_LOGIN',
      resourceType: 'account',
      resourceId: account.id,
      deviceId: session.device_id,
      ipAddress,
    });

    return session;
  }

  // ============================================================================
  // SIGN IN WITH GOOGLE (OIDC ID TOKEN JWKS VERIFICATION)
  // ============================================================================

  async signInWithGoogle(dto: GoogleSignInDto, ipAddress?: string) {
    const claims = await this.verifyGoogleIdToken(dto.idToken);
    const googleSub = claims.sub;
    const email = claims.email?.trim().toLowerCase();

    let account = await this.prisma.account.findUnique({
      where: { googleSubjectId: googleSub },
    });

    if (!account && email) {
      account = await this.prisma.account.findUnique({ where: { email } });
      if (account) {
        const providers = Array.isArray(account.authProviders)
          ? Array.from(new Set([...(account.authProviders as string[]), 'google']))
          : ['google'];
        account = await this.prisma.account.update({
          where: { id: account.id },
          data: {
            googleSubjectId: googleSub,
            emailVerified: true,
            emailVerifiedAt: account.emailVerifiedAt ?? new Date(),
            authProviders: providers,
            lastLoginAt: new Date(),
          },
        });
      }
    }

    if (!account) {
      if (!email) {
        throw new BadRequestException({
          error_code: 'GOOGLE_EMAIL_REQUIRED',
          message: 'Google ID token did not include an email address.',
        });
      }
      const firstName = claims.given_name?.trim() ?? '';
      const lastName = claims.family_name?.trim() ?? '';
      const displayName =
        claims.name?.trim() || [firstName, lastName].filter(Boolean).join(' ');
      account = await this.prisma.account.create({
        data: {
          email,
          googleSubjectId: googleSub,
          emailVerified: true,
          emailVerifiedAt: new Date(),
          authProviders: ['google'],
          firstName,
          lastName,
          displayName,
          lastLoginAt: new Date(),
          entitlements: {
            create: {
              tier: EntitlementTier.CORE,
              isActive: true,
              source: 'default',
            },
          },
        },
      });
    } else if (account.isDeleted) {
      throw new ForbiddenException({
        error_code: 'ACCOUNT_DELETED',
        message: 'This account is scheduled for deletion.',
      });
    }

    const session = await this.createOrRotateDeviceSession(account, dto);

    await this.audit.record({
      actorUserId: account.id,
      actorRole: account.role,
      action: 'AUTH_GOOGLE_LOGIN',
      resourceType: 'account',
      resourceId: account.id,
      deviceId: session.device_id,
      ipAddress,
    });

    return session;
  }

  // ============================================================================
  // UNIFIED FIREBASE AUTH (GOOGLE + APPLE VIA SINGLE FIREBASE SPARK PROJECT)
  // ============================================================================

  async signInWithFirebase(dto: FirebaseSignInDto, ipAddress?: string) {
    const decoded = await verifyFirebaseIdToken(this.config, dto.idToken);

    const providerId = decoded.firebase?.sign_in_provider ?? 'firebase';
    const providerTag =
      providerId === 'apple.com'
        ? 'apple'
        : providerId === 'google.com'
          ? 'google'
          : 'firebase';

    const identities = (decoded.firebase?.identities ?? {}) as Record<
      string,
      string[]
    >;
    const providerSub = identities[providerId]?.[0] || decoded.uid;
    const email = decoded.email?.trim().toLowerCase();

    let account =
      providerTag === 'google'
        ? await this.prisma.account.findUnique({
            where: { googleSubjectId: providerSub },
          })
        : providerTag === 'apple'
          ? await this.prisma.account.findUnique({
              where: { appleSubjectId: providerSub },
            })
          : null;

    if (!account && email) {
      account = await this.prisma.account.findUnique({ where: { email } });
      if (account) {
        const providers = Array.isArray(account.authProviders)
          ? Array.from(
              new Set([...(account.authProviders as string[]), providerTag]),
            )
          : [providerTag];
        account = await this.prisma.account.update({
          where: { id: account.id },
          data: {
            ...(providerTag === 'google' ? { googleSubjectId: providerSub } : {}),
            ...(providerTag === 'apple' ? { appleSubjectId: providerSub } : {}),
            emailVerified: account.emailVerified || Boolean(decoded.email_verified),
            emailVerifiedAt:
              account.emailVerifiedAt ??
              (decoded.email_verified ? new Date() : null),
            authProviders: providers,
            lastLoginAt: new Date(),
          },
        });
      }
    }

    if (!account) {
      if (!email) {
        throw new BadRequestException({
          error_code: 'FIREBASE_EMAIL_REQUIRED',
          message: 'Firebase ID token did not include an email address.',
        });
      }
      const rawName = typeof decoded.name === 'string' ? decoded.name.trim() : '';
      const [fallbackFirst, ...restName] = rawName ? rawName.split(/\s+/) : [''];
      const firstName = dto.firstName?.trim() || fallbackFirst;
      const lastName = dto.lastName?.trim() || restName.join(' ');
      const displayName =
        rawName || [firstName, lastName].filter(Boolean).join(' ');

      account = await this.prisma.account.create({
        data: {
          email,
          ...(providerTag === 'google' ? { googleSubjectId: providerSub } : {}),
          ...(providerTag === 'apple' ? { appleSubjectId: providerSub } : {}),
          emailVerified: Boolean(decoded.email_verified),
          emailVerifiedAt: decoded.email_verified ? new Date() : null,
          authProviders: [providerTag],
          firstName,
          lastName,
          displayName,
          lastLoginAt: new Date(),
          entitlements: {
            create: {
              tier: EntitlementTier.CORE,
              isActive: true,
              source: 'default',
            },
          },
        },
      });
    } else if (account.isDeleted) {
      throw new ForbiddenException({
        error_code: 'ACCOUNT_DELETED',
        message: 'This account is scheduled for deletion.',
      });
    }

    const session = await this.createOrRotateDeviceSession(account, dto);

    await this.audit.record({
      actorUserId: account.id,
      actorRole: account.role,
      action: 'AUTH_FIREBASE_LOGIN',
      resourceType: 'account',
      resourceId: account.id,
      deviceId: session.device_id,
      ipAddress,
      metadata: { provider: providerId },
    });

    return session;
  }

  // ============================================================================
  // REFRESH TOKEN ROTATION & LOGOUT
  // ============================================================================

  async refresh(dto: RefreshTokenDto, ipAddress?: string) {
    let payload: JwtRefreshPayload;
    try {
      payload = await this.jwtService.verifyAsync<JwtRefreshPayload>(
        dto.refreshToken,
        {
          secret: this.config.get<string>('JWT_REFRESH_SECRET'),
        },
      );
    } catch {
      throw new UnauthorizedException({
        error_code: 'REFRESH_TOKEN_INVALID',
        message: 'Refresh token is invalid or expired.',
      });
    }

    if (payload.typ !== 'refresh' || !payload.sub || !payload.did) {
      throw new UnauthorizedException({
        error_code: 'REFRESH_TOKEN_INVALID',
        message: 'Refresh token payload is invalid.',
      });
    }

    const device = await this.prisma.trustedDevice.findFirst({
      where: { id: payload.did, userId: payload.sub },
      include: { user: true },
    });

    if (!device || device.isRevoked || !device.user || device.user.isDeleted) {
      throw new UnauthorizedException({
        error_code: 'SESSION_REVOKED',
        message: 'This device session has been revoked. Please sign in again.',
      });
    }

    const presentedHash = sha256Hex(dto.refreshToken);
    if (!device.refreshTokenHash || device.refreshTokenHash !== presentedHash) {
      // Refresh token reuse detected -> immediately revoke compromised device session
      await this.prisma.trustedDevice.update({
        where: { id: device.id },
        data: {
          isRevoked: true,
          revokedAt: new Date(),
          refreshTokenHash: null,
        },
      });

      await this.audit.record({
        actorUserId: device.userId,
        actorRole: device.user.role,
        action: 'AUTH_REFRESH_REUSE_DETECTED',
        resourceType: 'trusted_device',
        resourceId: device.id,
        deviceId: device.id,
        ipAddress,
      });

      throw new UnauthorizedException({
        error_code: 'REFRESH_TOKEN_REUSED',
        message: 'Session invalidated for security. Please sign in again.',
      });
    }

    const tokens = await this.issueTokenPair(device.user, device.id);

    await this.prisma.trustedDevice.update({
      where: { id: device.id },
      data: {
        refreshTokenHash: sha256Hex(tokens.refreshToken),
        lastActiveAt: new Date(),
      },
    });

    return this.buildAuthContract(
      device.user,
      device.id,
      tokens.accessToken,
      tokens.refreshToken,
    );
  }

  async logout(user: AuthenticatedUser, ipAddress?: string) {
    await this.prisma.trustedDevice.updateMany({
      where: { id: user.deviceId, userId: user.userId },
      data: {
        isRevoked: true,
        revokedAt: new Date(),
        refreshTokenHash: null,
      },
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_LOGOUT',
      resourceType: 'trusted_device',
      resourceId: user.deviceId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { signed_out: true };
  }

  // ============================================================================
  // EMAIL VERIFICATION & PASSWORD RESET / CHANGE
  // ============================================================================

  async verifyEmail(dto: VerifyEmailDto) {
    const tokenHash = sha256Hex(dto.token.trim());
    const record = await this.prisma.authToken.findUnique({
      where: { tokenHash },
    });

    if (
      !record ||
      record.purpose !== AuthTokenPurpose.EMAIL_VERIFICATION ||
      record.usedAt ||
      record.expiresAt < new Date()
    ) {
      throw new BadRequestException({
        error_code: 'VERIFICATION_TOKEN_INVALID',
        message: 'Email verification token is invalid or has expired.',
      });
    }

    await this.prisma.$transaction([
      this.prisma.authToken.update({
        where: { id: record.id },
        data: { usedAt: new Date() },
      }),
      this.prisma.account.update({
        where: { id: record.userId },
        data: {
          emailVerified: true,
          emailVerifiedAt: new Date(),
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: record.userId,
      action: 'AUTH_EMAIL_VERIFIED',
      resourceType: 'account',
      resourceId: record.userId,
    });

    return { email_verified: true };
  }

  async resendVerification(user: AuthenticatedUser) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Account not found.',
      });
    }
    if (account.emailVerified) {
      return { email_verified: true, sent: false };
    }

    const rawToken = await this.issueAuthToken(
      account.id,
      AuthTokenPurpose.EMAIL_VERIFICATION,
      EMAIL_VERIFY_TTL_MS,
    );
    await this.mailer.sendEmailVerification(account.email, rawToken);
    return { email_verified: false, sent: true };
  }

  async forgotPassword(dto: ForgotPasswordDto, ipAddress?: string) {
    const email = dto.email.trim().toLowerCase();
    const account = await this.prisma.account.findUnique({ where: { email } });

    // Always return generic success to avoid email enumeration
    if (account && !account.isDeleted) {
      const rawToken = await this.issueAuthToken(
        account.id,
        AuthTokenPurpose.PASSWORD_RESET,
        PASSWORD_RESET_TTL_MS,
      );
      await this.mailer.sendPasswordReset(account.email, rawToken);

      await this.audit.record({
        actorUserId: account.id,
        actorRole: account.role,
        action: 'AUTH_PASSWORD_RESET_REQUESTED',
        resourceType: 'account',
        resourceId: account.id,
        ipAddress,
      });
    }

    return {
      accepted: true,
      message:
        'If an account exists for that email, a password reset link has been sent.',
    };
  }

  async resetPassword(dto: ResetPasswordDto, ipAddress?: string) {
    const strengthError = validatePasswordStrength(dto.newPassword);
    if (strengthError) {
      throw new BadRequestException({
        error_code: 'WEAK_PASSWORD',
        message: strengthError,
      });
    }

    const tokenHash = sha256Hex(dto.token.trim());
    const record = await this.prisma.authToken.findUnique({
      where: { tokenHash },
    });

    if (
      !record ||
      record.purpose !== AuthTokenPurpose.PASSWORD_RESET ||
      record.usedAt ||
      record.expiresAt < new Date()
    ) {
      throw new BadRequestException({
        error_code: 'RESET_TOKEN_INVALID',
        message: 'Password reset token is invalid or has expired.',
      });
    }

    const newHash = await hashPassword(dto.newPassword);

    // Password change invalidates all existing device sessions (Backend Part 4 p. 6)
    await this.prisma.$transaction([
      this.prisma.authToken.update({
        where: { id: record.id },
        data: { usedAt: new Date() },
      }),
      this.prisma.account.update({
        where: { id: record.userId },
        data: {
          passwordHash: newHash,
          passwordChangedAt: new Date(),
          failedLoginAttempts: 0,
          lockedUntil: null,
        },
      }),
      this.prisma.trustedDevice.updateMany({
        where: { userId: record.userId, isRevoked: false },
        data: {
          isRevoked: true,
          revokedAt: new Date(),
          refreshTokenHash: null,
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: record.userId,
      action: 'AUTH_PASSWORD_RESET_COMPLETED',
      resourceType: 'account',
      resourceId: record.userId,
      ipAddress,
    });

    return { password_reset: true };
  }

  async changePassword(
    user: AuthenticatedUser,
    dto: ChangePasswordDto,
    ipAddress?: string,
  ) {
    const strengthError = validatePasswordStrength(dto.newPassword);
    if (strengthError) {
      throw new BadRequestException({
        error_code: 'WEAK_PASSWORD',
        message: strengthError,
      });
    }

    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account || !account.passwordHash) {
      throw new BadRequestException({
        error_code: 'PASSWORD_NOT_SET',
        message: 'Password change is not available for this account.',
      });
    }

    const validCurrent = await verifyPassword(
      dto.currentPassword,
      account.passwordHash,
    );
    if (!validCurrent) {
      throw new UnauthorizedException({
        error_code: 'INVALID_CURRENT_PASSWORD',
        message: 'Current password is incorrect.',
      });
    }

    const newHash = await hashPassword(dto.newPassword);

    // Revoke all other devices while keeping the active changing device signed in
    await this.prisma.$transaction([
      this.prisma.account.update({
        where: { id: account.id },
        data: {
          passwordHash: newHash,
          passwordChangedAt: new Date(),
        },
      }),
      this.prisma.trustedDevice.updateMany({
        where: {
          userId: account.id,
          id: { not: user.deviceId },
          isRevoked: false,
        },
        data: {
          isRevoked: true,
          revokedAt: new Date(),
          refreshTokenHash: null,
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_PASSWORD_CHANGED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { password_changed: true, other_devices_revoked: true };
  }

  async requestEmailChange(
    user: AuthenticatedUser,
    dto: ChangeEmailRequestDto,
    ipAddress?: string,
  ) {
    const newEmail = dto.newEmail.trim().toLowerCase();
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account || account.isDeleted) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Account not found.',
      });
    }

    if (account.passwordHash) {
      if (!dto.currentPassword) {
        throw new UnauthorizedException({
          error_code: 'CURRENT_PASSWORD_REQUIRED',
          message: 'Current password confirmation is required to change your email.',
        });
      }
      const valid = await verifyPassword(dto.currentPassword, account.passwordHash);
      if (!valid) {
        throw new UnauthorizedException({
          error_code: 'INVALID_CURRENT_PASSWORD',
          message: 'Current password is incorrect.',
        });
      }
    }

    if (newEmail === account.email.toLowerCase()) {
      throw new BadRequestException({
        error_code: 'EMAIL_UNCHANGED',
        message: 'The new email address matches your current email address.',
      });
    }

    const collision = await this.prisma.account.findUnique({
      where: { email: newEmail },
    });
    if (collision) {
      throw new ConflictException({
        error_code: 'EMAIL_ALREADY_REGISTERED',
        message: 'An account with this email address already exists.',
      });
    }

    const rawToken = await this.issueAuthToken(
      account.id,
      AuthTokenPurpose.EMAIL_CHANGE,
      PASSWORD_RESET_TTL_MS,
      newEmail,
    );
    await this.mailer.sendEmailChangeVerification(newEmail, rawToken);

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_EMAIL_CHANGE_REQUESTED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { confirmation_sent: true, pending_email: newEmail };
  }

  async confirmEmailChange(dto: ConfirmEmailChangeDto, ipAddress?: string) {
    const tokenHash = sha256Hex(dto.token.trim());
    const record = await this.prisma.authToken.findUnique({
      where: { tokenHash },
    });

    if (
      !record ||
      record.purpose !== AuthTokenPurpose.EMAIL_CHANGE ||
      !record.pendingEmail ||
      record.usedAt ||
      record.expiresAt < new Date()
    ) {
      throw new BadRequestException({
        error_code: 'EMAIL_CHANGE_TOKEN_INVALID',
        message: 'Email change token is invalid or has expired.',
      });
    }

    const collision = await this.prisma.account.findUnique({
      where: { email: record.pendingEmail },
    });
    if (collision && collision.id !== record.userId) {
      throw new ConflictException({
        error_code: 'EMAIL_ALREADY_REGISTERED',
        message: 'That email address is already registered to another account.',
      });
    }

    await this.prisma.$transaction([
      this.prisma.authToken.update({
        where: { id: record.id },
        data: { usedAt: new Date() },
      }),
      this.prisma.account.update({
        where: { id: record.userId },
        data: {
          email: record.pendingEmail,
          emailVerified: true,
          emailVerifiedAt: new Date(),
          recordVersion: { increment: 1 },
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: record.userId,
      action: 'AUTH_EMAIL_CHANGED',
      resourceType: 'account',
      resourceId: record.userId,
      ipAddress,
    });

    return { email_changed: true, email: record.pendingEmail };
  }

  async updateCurrentPushToken(
    user: AuthenticatedUser,
    dto: UpdatePushTokenDto,
  ) {
    const token = dto.pushToken?.trim() || null;
    await this.prisma.trustedDevice.updateMany({
      where: { id: user.deviceId, userId: user.userId, isRevoked: false },
      data: { pushToken: token, lastActiveAt: new Date() },
    });
    return { updated: true, push_enabled: Boolean(token) };
  }

  // ============================================================================
  // TRUSTED DEVICES MANAGEMENT (Part 4 p. 6 & MORE Page 4 p. 5)
  // ============================================================================

  async listDevices(user: AuthenticatedUser) {
    const devices = await this.prisma.trustedDevice.findMany({
      where: { userId: user.userId, isRevoked: false },
      orderBy: { lastActiveAt: 'desc' },
      select: {
        id: true,
        deviceName: true,
        platform: true,
        appVersion: true,
        isTrustedFor2fa: true,
        lastActiveAt: true,
        createdAt: true,
      },
    });

    return devices.map((d) => ({
      device_id: d.id,
      device_name: d.deviceName,
      platform: d.platform,
      app_version: d.appVersion,
      is_trusted_for_2fa: d.isTrustedFor2fa,
      is_current: d.id === user.deviceId,
      last_active_at: d.lastActiveAt.toISOString(),
      created_at: d.createdAt.toISOString(),
    }));
  }

  async revokeDevice(
    user: AuthenticatedUser,
    targetDeviceId: string,
    ipAddress?: string,
  ) {
    if (targetDeviceId === user.deviceId) {
      throw new BadRequestException({
        error_code: 'CANNOT_REVOKE_CURRENT_DEVICE',
        message:
          'You cannot revoke the current active device here. Use Sign Out instead.',
      });
    }

    const existing = await this.prisma.trustedDevice.findFirst({
      where: {
        id: targetDeviceId,
        userId: user.userId,
        isRevoked: false,
      },
    });

    if (!existing) {
      throw new NotFoundException({
        error_code: 'DEVICE_NOT_FOUND',
        message: 'Connected device not found.',
      });
    }

    await this.prisma.trustedDevice.update({
      where: { id: existing.id },
      data: {
        isRevoked: true,
        revokedAt: new Date(),
        refreshTokenHash: null,
      },
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_DEVICE_REVOKED',
      resourceType: 'trusted_device',
      resourceId: existing.id,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { revoked_device_id: existing.id };
  }

  // ============================================================================
  // 2FA TOTP (Two Factor Authentication Spec)
  // ============================================================================

  async setup2fa(user: AuthenticatedUser) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Account not found.',
      });
    }

    const secret = generateTotpSecret();
    const encKey = this.config.get<string>('TOTP_ENCRYPTION_KEY', '');
    const encryptedSecret = encryptAtRest(secret, encKey);

    await this.prisma.account.update({
      where: { id: account.id },
      data: { totpSecretEnc: encryptedSecret },
    });

    return {
      secret,
      otpauth_uri: buildOtpAuthUri(account.email, secret, 'ULVENIK'),
    };
  }

  async enable2fa(
    user: AuthenticatedUser,
    dto: Enable2faDto,
    ipAddress?: string,
  ) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account || !account.totpSecretEnc) {
      throw new BadRequestException({
        error_code: 'TWO_FACTOR_NOT_INITIALISED',
        message: 'Please initiate 2FA setup before enabling.',
      });
    }

    const encKey = this.config.get<string>('TOTP_ENCRYPTION_KEY', '');
    const secret = decryptAtRest(account.totpSecretEnc, encKey);
    if (!verifyTotpCode(secret, dto.totpCode)) {
      throw new BadRequestException({
        error_code: 'INVALID_TOTP_CODE',
        message: 'The 6-digit verification code is invalid.',
      });
    }

    const recoveryCodes = generateRecoveryCodes(10);
    const hashedCodes = recoveryCodes.map((c) => sha256Hex(c));

    await this.prisma.account.update({
      where: { id: account.id },
      data: {
        totpEnabled: true,
        recoveryCodesEnc: hashedCodes,
      },
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_2FA_ENABLED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return {
      totp_enabled: true,
      recovery_codes: recoveryCodes,
    };
  }

  async disable2fa(
    user: AuthenticatedUser,
    dto: Disable2faDto,
    ipAddress?: string,
  ) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account || !account.totpEnabled) {
      throw new BadRequestException({
        error_code: 'TWO_FACTOR_NOT_ENABLED',
        message: 'Two-factor authentication is not enabled on this account.',
      });
    }

    if (account.passwordHash) {
      const ok = await verifyPassword(
        dto.currentPassword,
        account.passwordHash,
      );
      if (!ok) {
        throw new UnauthorizedException({
          error_code: 'INVALID_CURRENT_PASSWORD',
          message: 'Current password confirmation failed.',
        });
      }
    }

    const verified2fa = await this.verifySecondFactor(
      account,
      dto.totpCode,
      dto.recoveryCode,
    );
    if (!verified2fa) {
      throw new UnauthorizedException({
        error_code: 'INVALID_TOTP_CODE',
        message: 'Valid 2FA verification code or recovery code is required.',
      });
    }

    await this.prisma.$transaction([
      this.prisma.account.update({
        where: { id: account.id },
        data: {
          totpEnabled: false,
          totpSecretEnc: null,
          recoveryCodesEnc: Prisma.DbNull,
        },
      }),
      this.prisma.trustedDevice.updateMany({
        where: { userId: account.id },
        data: { isTrustedFor2fa: false },
      }),
    ]);

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_2FA_DISABLED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { totp_enabled: false };
  }

  async regenerateRecoveryCodes(
    user: AuthenticatedUser,
    dto: RegenerateRecoveryCodesDto,
    ipAddress?: string,
  ) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!account || !account.totpEnabled || !account.totpSecretEnc) {
      throw new BadRequestException({
        error_code: 'TWO_FACTOR_NOT_ENABLED',
        message: 'Two-factor authentication is not enabled.',
      });
    }

    if (account.passwordHash) {
      const ok = await verifyPassword(
        dto.currentPassword,
        account.passwordHash,
      );
      if (!ok) {
        throw new UnauthorizedException({
          error_code: 'INVALID_CURRENT_PASSWORD',
          message: 'Current password confirmation failed.',
        });
      }
    }

    const encKey = this.config.get<string>('TOTP_ENCRYPTION_KEY', '');
    const secret = decryptAtRest(account.totpSecretEnc, encKey);
    if (!verifyTotpCode(secret, dto.totpCode)) {
      throw new UnauthorizedException({
        error_code: 'INVALID_TOTP_CODE',
        message: 'The 6-digit verification code is invalid.',
      });
    }

    const recoveryCodes = generateRecoveryCodes(10);
    const hashedCodes = recoveryCodes.map((c) => sha256Hex(c));

    await this.prisma.account.update({
      where: { id: account.id },
      data: { recoveryCodesEnc: hashedCodes },
    });

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'AUTH_2FA_RECOVERY_CODES_REGENERATED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
    });

    return { recovery_codes: recoveryCodes };
  }

  // ============================================================================
  // INTERNAL HELPERS
  // ============================================================================

  private async verifySecondFactor(
    account: Account,
    totpCode?: string,
    recoveryCode?: string,
  ): Promise<boolean> {
    if (totpCode && account.totpSecretEnc) {
      const encKey = this.config.get<string>('TOTP_ENCRYPTION_KEY', '');
      const secret = decryptAtRest(account.totpSecretEnc, encKey);
      if (verifyTotpCode(secret, totpCode)) {
        return true;
      }
    }

    if (recoveryCode && Array.isArray(account.recoveryCodesEnc)) {
      const normalized = recoveryCode.trim().toUpperCase();
      const targetHash = sha256Hex(normalized);
      const hashes = account.recoveryCodesEnc as string[];
      const idx = hashes.indexOf(targetHash);
      if (idx !== -1) {
        // Consume single-use recovery code atomically
        const remaining = hashes.filter((_, i) => i !== idx);
        await this.prisma.account.update({
          where: { id: account.id },
          data: { recoveryCodesEnc: remaining },
        });
        return true;
      }
    }

    return false;
  }

  private async issueAuthToken(
    userId: string,
    purpose: AuthTokenPurpose,
    ttlMs: number,
    pendingEmail?: string,
  ): Promise<string> {
    const rawToken = generateOpaqueToken(32);
    await this.prisma.authToken.create({
      data: {
        userId,
        purpose,
        tokenHash: sha256Hex(rawToken),
        pendingEmail: pendingEmail ?? null,
        expiresAt: new Date(Date.now() + ttlMs),
      },
    });
    return rawToken;
  }

  private async createOrRotateDeviceSession(
    account: Account,
    deviceDto: DeviceMetadataDto,
    trustDeviceFor2fa = false,
  ) {
    const existingById = deviceDto.deviceId
      ? await this.prisma.trustedDevice.findUnique({
          where: { id: deviceDto.deviceId },
        })
      : null;

    const existingDevice =
      existingById && existingById.userId === account.id ? existingById : null;

    // If the supplied deviceId already belongs to a different account on this shared phone,
    // issue a fresh UUIDv4 device session ID for this account instead of colliding on PK.
    const deviceId = existingDevice
      ? existingDevice.id
      : existingById
        ? uuidv4()
        : (deviceDto.deviceId ?? uuidv4());
    const tokens = await this.issueTokenPair(account, deviceId);
    const refreshTokenHash = sha256Hex(tokens.refreshToken);

    if (existingDevice) {
      await this.prisma.trustedDevice.update({
        where: { id: deviceId },
        data: {
          deviceName: deviceDto.deviceName,
          platform: deviceDto.platform,
          appVersion: deviceDto.appVersion ?? '',
          ...(deviceDto.pushToken !== undefined
            ? { pushToken: deviceDto.pushToken?.trim() || null }
            : {}),
          refreshTokenHash,
          isRevoked: false,
          revokedAt: null,
          isTrustedFor2fa: trustDeviceFor2fa || existingDevice.isTrustedFor2fa,
          lastActiveAt: new Date(),
        },
      });
    } else {
      await this.prisma.trustedDevice.create({
        data: {
          id: deviceId,
          userId: account.id,
          deviceName: deviceDto.deviceName,
          platform: deviceDto.platform,
          appVersion: deviceDto.appVersion ?? '',
          pushToken: deviceDto.pushToken?.trim() || null,
          refreshTokenHash,
          isTrustedFor2fa: trustDeviceFor2fa,
          lastActiveAt: new Date(),
        },
      });
    }

    return this.buildAuthContract(
      account,
      deviceId,
      tokens.accessToken,
      tokens.refreshToken,
    );
  }

  private async issueTokenPair(account: Account, deviceId: string) {
    const accessPayload: JwtAccessPayload = {
      sub: account.id,
      email: account.email,
      role: account.role,
      did: deviceId,
      typ: 'access',
    };

    const refreshPayload: JwtRefreshPayload = {
      sub: account.id,
      did: deviceId,
      jti: uuidv4(),
      typ: 'refresh',
    };

    const accessTtl = this.config.get<string>('JWT_ACCESS_TTL', '15m');
    const refreshTtl = this.config.get<string>('JWT_REFRESH_TTL', '30d');

    const [accessToken, refreshToken] = await Promise.all([
      this.jwtService.signAsync(accessPayload, {
        secret: this.config.get<string>('JWT_ACCESS_SECRET'),
        expiresIn: accessTtl as `${number}${'s' | 'm' | 'h' | 'd'}`,
      }),
      this.jwtService.signAsync(refreshPayload, {
        secret: this.config.get<string>('JWT_REFRESH_SECRET'),
        expiresIn: refreshTtl as `${number}${'s' | 'm' | 'h' | 'd'}`,
      }),
    ]);

    return { accessToken, refreshToken };
  }

  private async buildAuthContract(
    account: Account,
    deviceId: string,
    accessToken: string,
    refreshToken: string,
  ) {
    const entitlementsRows = await this.prisma.entitlement.findMany({
      where: {
        ownerUserId: account.id,
        isActive: true,
        OR: [{ expiresAt: null }, { expiresAt: { gt: new Date() } }],
      },
      select: { tier: true, expiresAt: true },
    });

    const activeSub = await this.prisma.subscription.findFirst({
      where: { ownerUserId: account.id },
      orderBy: { updatedAt: 'desc' },
      select: { status: true, tier: true, currentPeriodEnd: true },
    });

    const tiers = Array.from(
      new Set<EntitlementTier>([
        EntitlementTier.CORE,
        ...entitlementsRows.map((e) => e.tier),
      ]),
    );

    return {
      access_token: accessToken,
      refresh_token: refreshToken,
      device_id: deviceId,
      user: {
        id: account.id,
        email: account.email,
        email_verified: account.emailVerified,
        first_name: account.firstName,
        last_name: account.lastName,
        display_name: account.displayName,
        avatar_media_id: account.avatarMediaId,
        role: account.role as AccountRole,
        totp_enabled: account.totpEnabled,
        preferences: account.preferences,
        notification_prefs: account.notificationPrefs,
      },
      entitlements: tiers,
      subscription: activeSub
        ? {
            status: activeSub.status,
            tier: activeSub.tier,
            current_period_end: activeSub.currentPeriodEnd?.toISOString() ?? null,
          }
        : { status: 'CORE_FREE', tier: EntitlementTier.CORE, current_period_end: null },
      sync: {
        server_time: new Date().toISOString(),
        recommended_action: 'PULL_DELTA',
      },
    };
  }

  private async verifyAppleIdentityToken(
    identityToken: string,
  ): Promise<{ sub: string; email?: string }> {
    const appleClientId = this.config.get<string>('APPLE_CLIENT_ID', '');
    if (!appleClientId) {
      throw new BadRequestException({
        error_code: 'APPLE_SIGNIN_NOT_CONFIGURED',
        message:
          'Sign in with Apple is not configured yet on this server (missing APPLE_CLIENT_ID).',
      });
    }

    const parts = identityToken.split('.');
    if (parts.length !== 3) {
      throw new UnauthorizedException({
        error_code: 'APPLE_TOKEN_INVALID',
        message: 'Invalid Apple identity token format.',
      });
    }

    const header = JSON.parse(
      Buffer.from(parts[0], 'base64url').toString('utf8'),
    ) as { kid?: string; alg?: string };
    const payload = JSON.parse(
      Buffer.from(parts[1], 'base64url').toString('utf8'),
    ) as { iss?: string; aud?: string; exp?: number; sub?: string; email?: string };

    if (
      payload.iss !== 'https://appleid.apple.com' ||
      payload.aud !== appleClientId ||
      !payload.sub ||
      !payload.exp ||
      payload.exp * 1000 < Date.now()
    ) {
      throw new UnauthorizedException({
        error_code: 'APPLE_TOKEN_INVALID',
        message: 'Apple identity token claims are invalid or expired.',
      });
    }

    const res = await fetch('https://appleid.apple.com/auth/keys');
    if (!res.ok) {
      throw new UnauthorizedException({
        error_code: 'APPLE_JWKS_UNAVAILABLE',
        message: 'Unable to fetch Apple signing keys.',
      });
    }

    const jwks = (await res.json()) as { keys: Array<crypto.JsonWebKey & { kid?: string }> };
    const jwk = jwks.keys.find((k) => k.kid === header.kid);
    if (!jwk) {
      throw new UnauthorizedException({
        error_code: 'APPLE_KEY_NOT_FOUND',
        message: 'Matching Apple public signing key not found.',
      });
    }

    const publicKey = crypto.createPublicKey({ key: jwk, format: 'jwk' });
    const signingInput = Buffer.from(`${parts[0]}.${parts[1]}`, 'utf8');
    const signature = Buffer.from(parts[2], 'base64url');
    const validSig = crypto.verify('RSA-SHA256', signingInput, publicKey, signature);

    if (!validSig) {
      throw new UnauthorizedException({
        error_code: 'APPLE_SIGNATURE_INVALID',
        message: 'Apple identity token signature verification failed.',
      });
    }

    return { sub: payload.sub, email: payload.email };
  }

  private async verifyGoogleIdToken(idToken: string): Promise<{
    sub: string;
    email?: string;
    email_verified?: boolean;
    given_name?: string;
    family_name?: string;
    name?: string;
  }> {
    const allowedAudiences = this.config
      .get<string>('GOOGLE_CLIENT_ID', '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);

    if (allowedAudiences.length === 0) {
      throw new BadRequestException({
        error_code: 'GOOGLE_SIGNIN_NOT_CONFIGURED',
        message:
          'Google Sign-In is not configured yet on this server (missing GOOGLE_CLIENT_ID).',
      });
    }

    const parts = idToken.split('.');
    if (parts.length !== 3) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_TOKEN_INVALID',
        message: 'Invalid Google ID token format.',
      });
    }

    const header = JSON.parse(
      Buffer.from(parts[0], 'base64url').toString('utf8'),
    ) as { kid?: string; alg?: string };
    const payload = JSON.parse(
      Buffer.from(parts[1], 'base64url').toString('utf8'),
    ) as {
      iss?: string;
      aud?: string;
      exp?: number;
      sub?: string;
      email?: string;
      email_verified?: boolean;
      given_name?: string;
      family_name?: string;
      name?: string;
    };

    const validIssuer =
      payload.iss === 'https://accounts.google.com' ||
      payload.iss === 'accounts.google.com';

    if (
      !validIssuer ||
      !payload.aud ||
      !allowedAudiences.includes(payload.aud) ||
      !payload.sub ||
      !payload.exp ||
      payload.exp * 1000 < Date.now()
    ) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_TOKEN_INVALID',
        message: 'Google ID token claims are invalid or expired.',
      });
    }

    const res = await fetch('https://www.googleapis.com/oauth2/v3/certs');
    if (!res.ok) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_JWKS_UNAVAILABLE',
        message: 'Unable to fetch Google signing keys.',
      });
    }

    const jwks = (await res.json()) as {
      keys: Array<crypto.JsonWebKey & { kid?: string }>;
    };
    const jwk = jwks.keys.find((k) => k.kid === header.kid);
    if (!jwk) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_KEY_NOT_FOUND',
        message: 'Matching Google public signing key not found.',
      });
    }

    const publicKey = crypto.createPublicKey({ key: jwk, format: 'jwk' });
    const signingInput = Buffer.from(`${parts[0]}.${parts[1]}`, 'utf8');
    const signature = Buffer.from(parts[2], 'base64url');
    const validSig = crypto.verify('RSA-SHA256', signingInput, publicKey, signature);

    if (!validSig) {
      throw new UnauthorizedException({
        error_code: 'GOOGLE_SIGNATURE_INVALID',
        message: 'Google ID token signature verification failed.',
      });
    }

    return {
      sub: payload.sub,
      email: payload.email,
      email_verified: payload.email_verified,
      given_name: payload.given_name,
      family_name: payload.family_name,
      name: payload.name,
    };
  }
}
