import {
  BadRequestException,
  Injectable,
  NotFoundException,
  Optional,
  UnauthorizedException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { verifyPassword } from '../../common/crypto/password.util';
import { MailerService } from '../../common/mailer/mailer.service';
import { PrismaService } from '../../database/prisma.service';
import { DeleteAccountRequestDto, UpdateProfileDto } from './dto/user.dto';

const ACCOUNT_DELETION_RETENTION_DAYS = 30;

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    @Optional() private readonly mailer?: MailerService,
  ) {}

  async getMe(user: AuthenticatedUser) {
    const account = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });

    if (!account || account.isDeleted) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Account not found.',
      });
    }

    return {
      id: account.id,
      email: account.email,
      email_verified: account.emailVerified,
      first_name: account.firstName,
      last_name: account.lastName,
      display_name: account.displayName,
      avatar_media_id: account.avatarMediaId,
      role: account.role,
      totp_enabled: account.totpEnabled,
      preferences: account.preferences,
      notification_prefs: account.notificationPrefs,
      entitlements: user.entitlements,
      record_version: account.recordVersion,
      created_at: account.createdAt.toISOString(),
      updated_at: account.updatedAt.toISOString(),
    };
  }

  async updateMe(user: AuthenticatedUser, dto: UpdateProfileDto) {
    const existing = await this.prisma.account.findUnique({
      where: { id: user.userId },
    });
    if (!existing || existing.isDeleted) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Account not found.',
      });
    }

    const mergedPrefs =
      dto.preferences !== undefined
        ? {
            ...(typeof existing.preferences === 'object' &&
            existing.preferences !== null
              ? (existing.preferences as Record<string, unknown>)
              : {}),
            ...dto.preferences,
          }
        : undefined;

    const mergedNotify =
      dto.notificationPrefs !== undefined
        ? {
            ...(typeof existing.notificationPrefs === 'object' &&
            existing.notificationPrefs !== null
              ? (existing.notificationPrefs as Record<string, unknown>)
              : {}),
            ...dto.notificationPrefs,
          }
        : undefined;

    const updated = await this.prisma.account.update({
      where: { id: existing.id },
      data: {
        firstName: dto.firstName?.trim(),
        lastName: dto.lastName?.trim(),
        displayName: dto.displayName?.trim(),
        avatarMediaId: dto.avatarMediaId,
        preferences: mergedPrefs as Prisma.InputJsonValue | undefined,
        notificationPrefs: mergedNotify as Prisma.InputJsonValue | undefined,
        recordVersion: { increment: 1 },
      },
    });

    return {
      id: updated.id,
      email: updated.email,
      email_verified: updated.emailVerified,
      first_name: updated.firstName,
      last_name: updated.lastName,
      display_name: updated.displayName,
      avatar_media_id: updated.avatarMediaId,
      role: updated.role,
      totp_enabled: updated.totpEnabled,
      preferences: updated.preferences,
      notification_prefs: updated.notificationPrefs,
      entitlements: user.entitlements,
      record_version: updated.recordVersion,
      updated_at: updated.updatedAt.toISOString(),
    };
  }

  async requestAccountDeletion(
    user: AuthenticatedUser,
    dto: DeleteAccountRequestDto,
    ipAddress?: string,
  ) {
    if (!dto.confirmPermanentDeletion) {
      throw new BadRequestException({
        error_code: 'DELETION_CONFIRMATION_REQUIRED',
        message: 'Explicit deletion confirmation is required.',
      });
    }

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
      const valid = await verifyPassword(dto.password, account.passwordHash);
      if (!valid) {
        throw new UnauthorizedException({
          error_code: 'REVERIFICATION_FAILED',
          message: 'Password re-verification failed.',
        });
      }
    }

    const now = new Date();
    const purgeAt = new Date(
      now.getTime() + ACCOUNT_DELETION_RETENTION_DAYS * 24 * 60 * 60 * 1000,
    );

    // Soft-delete with retention grace window + revoke all connected devices (Part 4 pp. 11-12)
    await this.prisma.$transaction([
      this.prisma.account.update({
        where: { id: account.id },
        data: {
          isDeleted: true,
          deletedAt: now,
          deletionRequestedAt: now,
          purgeScheduledAt: purgeAt,
          recordVersion: { increment: 1 },
        },
      }),
      this.prisma.trustedDevice.updateMany({
        where: { userId: account.id, isRevoked: false },
        data: {
          isRevoked: true,
          revokedAt: now,
          refreshTokenHash: null,
        },
      }),
    ]);

    await this.audit.record({
      actorUserId: user.userId,
      actorRole: user.role,
      action: 'ACCOUNT_DELETION_REQUESTED',
      resourceType: 'account',
      resourceId: user.userId,
      deviceId: user.deviceId,
      ipAddress,
      metadata: { purge_scheduled_at: purgeAt.toISOString() },
    });

    if (this.mailer) {
      await this.mailer.sendAccountDeletionScheduled(
        account.email,
        purgeAt,
        ACCOUNT_DELETION_RETENTION_DAYS,
      );
    }

    return {
      deletion_scheduled: true,
      retention_days: ACCOUNT_DELETION_RETENTION_DAYS,
      purge_scheduled_at: purgeAt.toISOString(),
    };
  }
}
