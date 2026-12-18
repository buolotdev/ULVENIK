import { BadRequestException, Logger, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  App,
  cert,
  getApps,
  initializeApp,
  ServiceAccount,
} from 'firebase-admin/app';
import type { DecodedIdToken } from 'firebase-admin/auth';

const FIREBASE_APP_NAME = 'ulvenik-firebase';
const logger = new Logger('FirebaseAdmin');

/**
 * Lazily initializes and caches the shared Firebase Admin SDK App instance
 * using `FIREBASE_SERVICE_ACCOUNT_JSON` (powers both FCM Push and Firebase Auth).
 */
export function getOrInitFirebaseApp(config: ConfigService): App | null {
  const existing = getApps().find((a) => a.name === FIREBASE_APP_NAME);
  if (existing) return existing;

  const raw = (config.get<string>('FIREBASE_SERVICE_ACCOUNT_JSON') ?? '').trim();
  if (!raw) return null;

  try {
    const parsed = JSON.parse(raw) as ServiceAccount & { private_key?: string };
    if (parsed.private_key && typeof parsed.private_key === 'string') {
      parsed.private_key = parsed.private_key.replace(/\\n/g, '\n');
    }
    return initializeApp({ credential: cert(parsed) }, FIREBASE_APP_NAME);
  } catch (error) {
    logger.error(
      `Failed to initialize Firebase Admin SDK: ${error instanceof Error ? error.message : 'unknown error'}`,
    );
    return null;
  }
}

/**
 * Verifies a Firebase Authentication ID token (Google, Apple, or Email) via firebase-admin/auth.
 * Loaded lazily to preserve CommonJS Jest compatibility when `jose` ESM is present.
 */
export async function verifyFirebaseIdToken(
  config: ConfigService,
  idToken: string,
): Promise<DecodedIdToken> {
  const app = getOrInitFirebaseApp(config);
  if (!app) {
    throw new BadRequestException({
      error_code: 'FIREBASE_AUTH_NOT_CONFIGURED',
      message:
        'Firebase Authentication is not configured yet (missing FIREBASE_SERVICE_ACCOUNT_JSON).',
    });
  }

  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const authMod = require('firebase-admin/auth') as {
    getAuth: (firebaseApp: App) => {
      verifyIdToken: (token: string) => Promise<DecodedIdToken>;
    };
  };

  try {
    return await authMod.getAuth(app).verifyIdToken(idToken);
  } catch {
    throw new UnauthorizedException({
      error_code: 'FIREBASE_TOKEN_INVALID',
      message: 'Firebase ID token is invalid or expired.',
    });
  }
}
