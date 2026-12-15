import { SetMetadata } from '@nestjs/common';
import { AccountRole, EntitlementTier } from '@prisma/client';

export const ROLES_KEY = 'requiredRoles';
export const Roles = (...roles: AccountRole[]) => SetMetadata(ROLES_KEY, roles);

export const ENTITLEMENTS_KEY = 'requiredEntitlements';
export const RequireEntitlement = (...tiers: EntitlementTier[]) =>
  SetMetadata(ENTITLEMENTS_KEY, tiers);
