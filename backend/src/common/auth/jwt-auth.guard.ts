import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { EntitlementTier } from '@prisma/client';
import { FastifyRequest } from 'fastify';
import { PrismaService } from '../../database/prisma.service';
import { AuthenticatedUser, JwtAccessPayload } from './auth.types';
import { IS_PUBLIC_KEY } from './public.decorator';

/**
 * Global server-enforced JWT authentication guard (Backend Part 4 pp. 1, 6, 9).
 * Verifies token signature, checks TrustedDevice has not been revoked,
 * ensures account is active/not deleted, and loads authoritative entitlements from DB.
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const request = context
      .switchToHttp()
      .getRequest<FastifyRequest & { user?: AuthenticatedUser }>();
    const token = this.extractBearerToken(request);

    if (!token) {
      throw new UnauthorizedException({
        error_code: 'AUTH_TOKEN_MISSING',
        message: 'Authentication token is required.',
      });
    }

    let payload: JwtAccessPayload;
    try {
      payload = await this.jwtService.verifyAsync<JwtAccessPayload>(token, {
        secret: this.config.get<string>('JWT_ACCESS_SECRET'),
      });
    } catch {
      throw new UnauthorizedException({
        error_code: 'AUTH_TOKEN_INVALID',
        message: 'Authentication token is invalid or expired.',
      });
    }

    if (payload.typ !== 'access' || !payload.sub || !payload.did) {
      throw new UnauthorizedException({
        error_code: 'AUTH_TOKEN_INVALID',
        message: 'Authentication token payload is invalid.',
      });
    }

    const device = await this.prisma.trustedDevice.findFirst({
      where: {
        id: payload.did,
        userId: payload.sub,
        isRevoked: false,
      },
      include: {
        user: {
          select: {
            id: true,
            email: true,
            role: true,
            isDeleted: true,
            entitlements: {
              where: {
                isActive: true,
                OR: [{ expiresAt: null }, { expiresAt: { gt: new Date() } }],
              },
              select: { tier: true },
            },
          },
        },
      },
    });

    if (!device || !device.user || device.user.isDeleted) {
      throw new UnauthorizedException({
        error_code: 'SESSION_REVOKED',
        message: 'This device session is no longer active. Please sign in again.',
      });
    }

    const activeEntitlements = new Set<EntitlementTier>([
      EntitlementTier.CORE,
      ...device.user.entitlements.map((e) => e.tier),
    ]);

    request.user = {
      userId: device.user.id,
      email: device.user.email,
      role: device.user.role,
      deviceId: device.id,
      entitlements: Array.from(activeEntitlements),
    };

    return true;
  }

  private extractBearerToken(request: FastifyRequest): string | null {
    const header = request.headers.authorization;
    if (!header || typeof header !== 'string') return null;
    const [scheme, token] = header.split(' ');
    if (scheme?.toLowerCase() !== 'bearer' || !token) return null;
    return token.trim();
  }
}
