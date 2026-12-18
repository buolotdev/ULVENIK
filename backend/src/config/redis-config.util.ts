import { ConfigService } from '@nestjs/config';

export interface ResolvedRedisOptions {
  host: string;
  port: number;
  username?: string;
  password?: string;
  db?: number;
  tls?: { rejectUnauthorized: boolean };
  maxRetriesPerRequest: null;
}

/**
 * Resolves Redis / Render Key Value connection settings.
 * Supports full `REDIS_URL` (`redis://` or TLS `rediss://`) first,
 * falling back to discrete `REDIS_HOST`, `REDIS_PORT`, and `REDIS_PASSWORD`.
 */
export function resolveRedisConnectionOptions(
  config: ConfigService,
): ResolvedRedisOptions {
  const redisUrl = (config.get<string>('REDIS_URL') ?? '').trim();
  if (redisUrl) {
    try {
      const parsed = new URL(redisUrl);
      const dbPath = parsed.pathname.replace(/^\//, '');
      const dbNum = dbPath ? Number(dbPath) : undefined;
      return {
        host: parsed.hostname || 'localhost',
        port: parsed.port ? Number(parsed.port) : 6379,
        username: parsed.username
          ? decodeURIComponent(parsed.username)
          : undefined,
        password: parsed.password
          ? decodeURIComponent(parsed.password)
          : config.get<string>('REDIS_PASSWORD') || undefined,
        ...(dbNum !== undefined && Number.isFinite(dbNum) ? { db: dbNum } : {}),
        ...(parsed.protocol === 'rediss:'
          ? { tls: { rejectUnauthorized: true } }
          : {}),
        maxRetriesPerRequest: null,
      };
    } catch {
      // Malformed REDIS_URL falls through cleanly to discrete fields
    }
  }

  return {
    host: config.get<string>('REDIS_HOST', 'localhost'),
    port: Number(config.get<number>('REDIS_PORT', 6379)),
    password: config.get<string>('REDIS_PASSWORD') || undefined,
    maxRetriesPerRequest: null,
  };
}
