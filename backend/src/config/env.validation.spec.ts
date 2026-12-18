import 'reflect-metadata';
import { ConfigService } from '@nestjs/config';
import { validateEnv } from './env.validation';
import { resolveRedisConnectionOptions } from './redis-config.util';

describe('EnvironmentValidation & Redis Config (Production Guards)', () => {
  const validProdEnv = {
    NODE_ENV: 'production',
    DATABASE_URL: 'postgresql://prod_user:strong_pw@db.internal:5432/ulvenik?sslmode=require',
    JWT_ACCESS_SECRET: 'prod-access-secret-99f8c7a6b5e4d3c2b1a09f8e7d6c5b4a',
    JWT_REFRESH_SECRET: 'prod-refresh-secret-11a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6',
    TOTP_ENCRYPTION_KEY:
      'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
    HEALTH_READY_TOKEN: 'prod-ready-probe-token-88a7b6c5',
    S3_ACCESS_KEY: 'AKIAEXAMPLEPRODKEY',
    S3_SECRET_KEY: 'example-production-s3-secret-key',
    CORS_ORIGINS: 'https://app.ulvenik.com,https://ulvenik.com',
    SWAGGER_ENABLED: 'false',
    S3_FORCE_PATH_STYLE: 'false',
  };

  it('rejects dev placeholder secrets and localhost CORS in production', () => {
    expect(() =>
      validateEnv({
        NODE_ENV: 'production',
        DATABASE_URL: 'postgresql://localhost/ulvenik',
        CORS_ORIGINS: 'http://localhost:3000',
        S3_ACCESS_KEY: 'ulvenik_minio',
        S3_SECRET_KEY: 'ulvenik_minio_secret',
      }),
    ).toThrow(/Production security configuration error/);
  });

  it('allows booting without S3 keys unless S3_REQUIRED=true', () => {
    const noS3 = validateEnv({
      ...validProdEnv,
      S3_ACCESS_KEY: '',
      S3_SECRET_KEY: '',
      S3_ENDPOINT: '',
    });
    expect(noS3.S3_ACCESS_KEY).toBe('');

    expect(() =>
      validateEnv({
        ...validProdEnv,
        S3_ACCESS_KEY: '',
        S3_SECRET_KEY: '',
        S3_REQUIRED: 'true',
      }),
    ).toThrow(/S3_ACCESS_KEY and S3_SECRET_KEY/);
  });

  it('accepts hardened production secrets and preserves explicit false flags as strings', () => {
    const parsed = validateEnv(validProdEnv);
    expect(parsed.NODE_ENV).toBe('production');
    expect(parsed.SWAGGER_ENABLED).toBe('false');
    expect(parsed.S3_FORCE_PATH_STYLE).toBe('false');
    expect(parsed.MALWARE_SCAN_ENABLED).toBe('false');
  });

  it('promotes RENDER_EXTERNAL_URL to CORS_ORIGINS & PUBLIC_API_URL and supports Render generateValue TOTP keys', () => {
    const renderEnv = validateEnv({
      ...validProdEnv,
      CORS_ORIGINS: 'http://localhost:3000',
      RENDER_EXTERNAL_URL: 'https://ulvenik-api.onrender.com',
      TOTP_ENCRYPTION_KEY: 'renderGeneratedRandomSecretValueAtLeast32Chars',
      ENABLE_IN_PROCESS_WORKERS: 'true',
    });
    expect(renderEnv.PUBLIC_API_URL).toBe('https://ulvenik-api.onrender.com');
    expect(renderEnv.CORS_ORIGINS).toBe('https://ulvenik-api.onrender.com');
    expect(renderEnv.ENABLE_IN_PROCESS_WORKERS).toBe('true');

    const workerEnv = validateEnv({
      ...validProdEnv,
      CORS_ORIGINS: '',
      PROCESS_ROLE: 'worker',
    });
    expect(workerEnv.PROCESS_ROLE).toBe('worker');
  });

  it('parses Render REDIS_URL (including rediss:// TLS) cleanly', () => {
    const tlsRedis = resolveRedisConnectionOptions({
      get: (k: string, d?: unknown) =>
        k === 'REDIS_URL'
          ? 'rediss://default:p%40ss@oregon-keyvalue.render.com:6379/2'
          : d,
    } as unknown as ConfigService);
    expect(tlsRedis.host).toBe('oregon-keyvalue.render.com');
    expect(tlsRedis.port).toBe(6379);
    expect(tlsRedis.username).toBe('default');
    expect(tlsRedis.password).toBe('p@ss');
    expect(tlsRedis.db).toBe(2);
    expect(tlsRedis.tls).toEqual({ rejectUnauthorized: true });
    expect(tlsRedis.maxRetriesPerRequest).toBeNull();
  });

  it('allows local defaults only when NODE_ENV is development or test', () => {
    const dev = validateEnv({
      NODE_ENV: 'development',
      DATABASE_URL: 'postgresql://ulvenik:ulvenik@localhost:5432/ulvenik_dev',
    });
    expect(dev.NODE_ENV).toBe('development');
  });
});
