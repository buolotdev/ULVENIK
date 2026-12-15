import { Params } from 'nestjs-pino';

/**
 * Sanitized structured logger configuration (Backend Part 7 pp. 8-9).
 * Strictly redacts credentials, tokens, payment fields, private notes, and raw health PII.
 */
export function buildPinoConfig(nodeEnv: string, logLevel: string): Params {
  const isDev = nodeEnv === 'development';

  return {
    pinoHttp: {
      level: logLevel || (isDev ? 'debug' : 'info'),
      redact: {
        paths: [
          'req.headers.authorization',
          'req.headers.cookie',
          'req.headers["x-health-token"]',
          'res.headers["set-cookie"]',
          'req.body.password',
          'req.body.currentPassword',
          'req.body.newPassword',
          'req.body.refreshToken',
          'req.body.refresh_token',
          'req.body.accessToken',
          'req.body.access_token',
          'req.body.totpSecret',
          'req.body.recoveryCode',
          'req.body.exportPassword',
          'req.body.notes',
          'req.body.privateNotes',
          'req.body.healthData',
          '*.password',
          '*.passwordHash',
          '*.refreshToken',
          '*.accessToken',
          '*.totpSecret',
        ],
        censor: '[REDACTED]',
      },
      transport: isDev
        ? {
            target: 'pino-pretty',
            options: {
              colorize: true,
              singleLine: true,
              translateTime: 'SYS:standard',
            },
          }
        : undefined,
      serializers: {
        req(req: { id?: string; method?: string; url?: string }) {
          return {
            id: req.id,
            method: req.method,
            url: req.url,
          };
        },
        res(res: { statusCode?: number }) {
          return {
            statusCode: res.statusCode,
          };
        },
      },
    },
  };
}
