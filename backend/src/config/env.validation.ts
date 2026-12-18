import { plainToInstance, Type } from 'class-transformer';
import {
  IsEnum,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Max,
  Min,
  validateSync,
} from 'class-validator';

enum NodeEnvironment {
  Development = 'development',
  Staging = 'staging',
  Production = 'production',
  Test = 'test',
}

const DEV_JWT_ACCESS_DEFAULT = 'dev-access-secret-min-32-chars-replace-in-prod';
const DEV_JWT_REFRESH_DEFAULT = 'dev-refresh-secret-min-32-chars-replace-in-prod';
const DEV_TOTP_KEY_DEFAULT =
  '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const DEV_HEALTH_TOKEN_DEFAULT = 'dev-health-ready-token-change-me';

export class EnvironmentVariables {
  @IsEnum(NodeEnvironment)
  @IsOptional()
  NODE_ENV: NodeEnvironment = NodeEnvironment.Development;

  @IsString()
  @IsOptional()
  APP_NAME = 'ULVENIK API';

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(65535)
  @IsOptional()
  PORT = 3000;

  @IsString()
  @IsOptional()
  API_PREFIX = 'api/v1';

  @IsString()
  @IsOptional()
  PUBLIC_API_URL = '';

  @IsString()
  @IsOptional()
  RENDER_EXTERNAL_URL = '';

  @IsIn(['api', 'worker', 'migrate'])
  @IsOptional()
  PROCESS_ROLE = 'api';

  @IsIn(['true', 'false'])
  @IsOptional()
  ENABLE_IN_PROCESS_WORKERS = 'false';

  @IsString()
  @IsOptional()
  CORS_ORIGINS = 'http://localhost:3000';

  @IsString()
  @IsOptional()
  LOG_LEVEL = 'info';

  @IsIn(['true', 'false'])
  @IsOptional()
  SWAGGER_ENABLED = 'true';

  @IsString()
  @IsOptional()
  HEALTH_READY_TOKEN = '';

  @IsString()
  DATABASE_URL!: string;

  @IsString()
  @IsOptional()
  REDIS_URL = '';

  @IsString()
  @IsOptional()
  REDIS_HOST = 'localhost';

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(65535)
  @IsOptional()
  REDIS_PORT = 6379;

  @IsString()
  @IsOptional()
  REDIS_PASSWORD = '';

  @IsString()
  @IsOptional()
  S3_ENDPOINT = '';

  @IsString()
  @IsOptional()
  S3_REGION = 'eu-west-2';

  @IsString()
  @IsOptional()
  S3_BUCKET = 'ulvenik-private-media';

  @IsString()
  @IsOptional()
  S3_ACCESS_KEY = '';

  @IsString()
  @IsOptional()
  S3_SECRET_KEY = '';

  @IsIn(['true', 'false'])
  @IsOptional()
  S3_FORCE_PATH_STYLE = 'true';

  @IsIn(['true', 'false'])
  @IsOptional()
  S3_REQUIRED = 'false';

  @Type(() => Number)
  @IsInt()
  @Min(1000)
  @IsOptional()
  THROTTLE_TTL_MS = 60000;

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @IsOptional()
  THROTTLE_LIMIT = 120;

  @IsString()
  @IsOptional()
  JWT_ACCESS_SECRET = DEV_JWT_ACCESS_DEFAULT;

  @IsString()
  @IsOptional()
  JWT_ACCESS_TTL = '15m';

  @IsString()
  @IsOptional()
  JWT_REFRESH_SECRET = DEV_JWT_REFRESH_DEFAULT;

  @IsString()
  @IsOptional()
  JWT_REFRESH_TTL = '30d';

  @IsString()
  @IsOptional()
  TOTP_ENCRYPTION_KEY = DEV_TOTP_KEY_DEFAULT;

  @IsString()
  @IsOptional()
  SMTP_HOST = 'localhost';

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(65535)
  @IsOptional()
  SMTP_PORT = 1025;

  @IsIn(['true', 'false'])
  @IsOptional()
  SMTP_SECURE = 'false';

  @IsString()
  @IsOptional()
  SMTP_USER = '';

  @IsString()
  @IsOptional()
  SMTP_PASSWORD = '';

  @IsString()
  @IsOptional()
  SMTP_FROM = 'no-reply@ulvenik.local';

  @IsString()
  @IsOptional()
  SUPPORT_EMAIL = 'support@ulvenik.local';

  @IsString()
  @IsOptional()
  APPLE_CLIENT_ID = '';

  @IsString()
  @IsOptional()
  GOOGLE_CLIENT_ID = '';

  @IsString()
  @IsOptional()
  APPLE_BUNDLE_ID = '';

  @IsString()
  @IsOptional()
  APPLE_APPSTORE_ISSUER_ID = '';

  @IsString()
  @IsOptional()
  APPLE_APPSTORE_KEY_ID = '';

  @IsString()
  @IsOptional()
  APPLE_APPSTORE_PRIVATE_KEY = '';

  @IsString()
  @IsOptional()
  APPLE_WEBHOOK_SECRET = '';

  @IsString()
  @IsOptional()
  GOOGLE_PLAY_PACKAGE_NAME = '';

  @IsString()
  @IsOptional()
  GOOGLE_PLAY_SERVICE_ACCOUNT = '';

  @IsString()
  @IsOptional()
  GOOGLE_WEBHOOK_SECRET = '';

  @IsString()
  @IsOptional()
  STRIPE_SECRET_KEY = '';

  @IsString()
  @IsOptional()
  STRIPE_WEBHOOK_SECRET = '';

  @IsString()
  @IsOptional()
  STRIPE_PRICE_TRAINER_PACK = '';

  @IsString()
  @IsOptional()
  STRIPE_PRICE_SPORT_PACK = '';

  @IsString()
  @IsOptional()
  WEB_WEBHOOK_SECRET = '';

  @IsString()
  @IsOptional()
  FIREBASE_SERVICE_ACCOUNT_JSON = '';

  @IsIn(['true', 'false'])
  @IsOptional()
  MALWARE_SCAN_ENABLED = 'false';

  @IsString()
  @IsOptional()
  CLAMAV_HOST = 'clamav';

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(65535)
  @IsOptional()
  CLAMAV_PORT = 3310;

  @Type(() => Number)
  @IsInt()
  @Min(1048576)
  @IsOptional()
  EXPORT_MAX_BYTES = 524288000; // 500 MB default ZIP archive ceiling

  @IsString()
  @IsOptional()
  FFMPEG_PATH = 'ffmpeg';

  @IsString()
  @IsOptional()
  FFPROBE_PATH = 'ffprobe';
}

export function validateEnv(config: Record<string, unknown>) {
  const validatedConfig = plainToInstance(EnvironmentVariables, config, {
    enableImplicitConversion: true,
  });

  const errors = validateSync(validatedConfig, {
    skipMissingProperties: false,
  });

  if (errors.length > 0) {
    const messages = errors
      .map((err) => `${err.property}: ${Object.values(err.constraints ?? {}).join(', ')}`)
      .join('; ');
    throw new Error(`Environment validation failed: ${messages}`);
  }

  const renderExternalUrl = validatedConfig.RENDER_EXTERNAL_URL.trim();
  if (renderExternalUrl.startsWith('https://')) {
    if (!validatedConfig.PUBLIC_API_URL.trim()) {
      validatedConfig.PUBLIC_API_URL = renderExternalUrl;
    }
    if (
      !validatedConfig.CORS_ORIGINS.trim() ||
      validatedConfig.CORS_ORIGINS === 'http://localhost:3000'
    ) {
      validatedConfig.CORS_ORIGINS = renderExternalUrl;
    }
  }

  const isHostedEnv =
    validatedConfig.NODE_ENV === NodeEnvironment.Production ||
    validatedConfig.NODE_ENV === NodeEnvironment.Staging;

  if (isHostedEnv) {
    const failures: string[] = [];

    if (
      !validatedConfig.JWT_ACCESS_SECRET ||
      validatedConfig.JWT_ACCESS_SECRET === DEV_JWT_ACCESS_DEFAULT ||
      validatedConfig.JWT_ACCESS_SECRET.length < 32
    ) {
      failures.push(
        'JWT_ACCESS_SECRET must be set to a unique secret (>= 32 chars) in staging/production.',
      );
    }

    if (
      !validatedConfig.JWT_REFRESH_SECRET ||
      validatedConfig.JWT_REFRESH_SECRET === DEV_JWT_REFRESH_DEFAULT ||
      validatedConfig.JWT_REFRESH_SECRET.length < 32
    ) {
      failures.push(
        'JWT_REFRESH_SECRET must be set to a unique secret (>= 32 chars) in staging/production.',
      );
    }

    if (
      !validatedConfig.TOTP_ENCRYPTION_KEY ||
      validatedConfig.TOTP_ENCRYPTION_KEY === DEV_TOTP_KEY_DEFAULT ||
      (!/^[0-9a-fA-F]{64}$/.test(validatedConfig.TOTP_ENCRYPTION_KEY) &&
        validatedConfig.TOTP_ENCRYPTION_KEY.length < 32)
    ) {
      failures.push(
        'TOTP_ENCRYPTION_KEY must be a unique 64-character hex string or secret (>= 32 chars) in staging/production.',
      );
    }

    if (
      !validatedConfig.HEALTH_READY_TOKEN ||
      validatedConfig.HEALTH_READY_TOKEN === DEV_HEALTH_TOKEN_DEFAULT ||
      validatedConfig.HEALTH_READY_TOKEN.length < 16
    ) {
      failures.push(
        'HEALTH_READY_TOKEN must be a unique token (>= 16 chars) in staging/production.',
      );
    }

    const hasS3Access = Boolean(validatedConfig.S3_ACCESS_KEY.trim());
    const hasS3Secret = Boolean(validatedConfig.S3_SECRET_KEY.trim());
    if (
      validatedConfig.S3_ACCESS_KEY === 'ulvenik_minio' ||
      validatedConfig.S3_SECRET_KEY === 'ulvenik_minio_secret' ||
      hasS3Access !== hasS3Secret ||
      (validatedConfig.S3_REQUIRED === 'true' && (!hasS3Access || !hasS3Secret))
    ) {
      failures.push(
        'S3_ACCESS_KEY and S3_SECRET_KEY must both be configured with production credentials (never dev MinIO defaults).',
      );
    }

    if (
      validatedConfig.NODE_ENV === NodeEnvironment.Production &&
      validatedConfig.PROCESS_ROLE !== 'worker' &&
      (!validatedConfig.CORS_ORIGINS.trim() ||
        /\blocalhost\b|\b127\.0\.0\.1\b/i.test(validatedConfig.CORS_ORIGINS))
    ) {
      failures.push(
        'CORS_ORIGINS must specify HTTPS production origins (no localhost) when NODE_ENV=production.',
      );
    }

    if (failures.length > 0) {
      throw new Error(`Production security configuration error: ${failures.join(' ')}`);
    }
  }

  return validatedConfig;
}
