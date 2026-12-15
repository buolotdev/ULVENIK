import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AccountRole, EntitlementTier } from '@prisma/client';
import { AuthenticatedUser } from './auth.types';
import { ENTITLEMENTS_KEY, ROLES_KEY } from './permissions.decorator';

@Injectable()
export class RolesGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const requiredRoles = this.reflector.getAllAndOverride<AccountRole[]>(
      ROLES_KEY,
      [context.getHandler(), context.getClass()],
    );
    if (!requiredRoles || requiredRoles.length === 0) return true;

    const request = context
      .switchToHttp()
      .getRequest<{ user?: AuthenticatedUser }>();
    const user = request.user;

    if (!user || !requiredRoles.includes(user.role)) {
      throw new ForbiddenException({
        error_code: 'INSUFFICIENT_ROLE',
        message: 'You do not have permission to perform this action.',
      });
    }
    return true;
  }
}

/**
 * Server-enforced Pack / Subscription entitlement guard (Backend Part 4 pp. 9-10).
 * Never trusts client-provided pack flags.
 */
@Injectable()
export class EntitlementGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const requiredTiers = this.reflector.getAllAndOverride<EntitlementTier[]>(
      ENTITLEMENTS_KEY,
      [context.getHandler(), context.getClass()],
    );
    if (!requiredTiers || requiredTiers.length === 0) return true;

    const request = context
      .switchToHttp()
      .getRequest<{ user?: AuthenticatedUser }>();
    const user = request.user;

    if (!user) {
      throw new ForbiddenException({
        error_code: 'ENTITLEMENT_REQUIRED',
        message: 'Active subscription entitlement is required.',
      });
    }

    if (user.role === AccountRole.ADMIN) return true;

    const hasAll = requiredTiers.every((tier) =>
      user.entitlements.includes(tier),
    );
    if (!hasAll) {
      throw new ForbiddenException({
        error_code: 'PACK_ENTITLEMENT_REQUIRED',
        message: `This feature requires an active entitlement: ${requiredTiers.join(', ')}.`,
      });
    }

    return true;
  }
}
