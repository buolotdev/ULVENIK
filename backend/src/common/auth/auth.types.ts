import { AccountRole, EntitlementTier } from '@prisma/client';

export interface JwtAccessPayload {
  sub: string;
  email: string;
  role: AccountRole;
  did: string; // trusted_devices.id
  typ: 'access';
}

export interface JwtRefreshPayload {
  sub: string;
  did: string;
  jti: string;
  typ: 'refresh';
}

export interface AuthenticatedUser {
  userId: string;
  email: string;
  role: AccountRole;
  deviceId: string;
  entitlements: EntitlementTier[];
}
