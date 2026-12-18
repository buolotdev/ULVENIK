import { RequestMethod, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import fastifyCompress from '@fastify/compress';
import fastifyCors from '@fastify/cors';
import fastifyHelmet from '@fastify/helmet';
import { FastifyRequest } from 'fastify';
import { Logger } from 'nestjs-pino';
import { AppModule } from './app.module';
import { WorkersService } from './modules/workers/workers.service';

async function bootstrap() {
  const app = await NestFactory.create<NestFastifyApplication>(
    AppModule,
    new FastifyAdapter({
      logger: false,
      trustProxy: true,
      bodyLimit: 100 * 1024 * 1024, // 100 MB for direct media binary uploads
    }),
    { bufferLogs: true },
  );

  const fastifyInstance = app.getHttpAdapter().getInstance();

  // Preserve raw bytes for webhook cryptographic signature checks (Stripe HMAC) while parsing JSON
  fastifyInstance.addContentTypeParser(
    'application/json',
    { parseAs: 'buffer' },
    (
      req: FastifyRequest & { rawBody?: Buffer },
      body: Buffer,
      done: (err: Error | null, parsed?: unknown) => void,
    ) => {
      req.rawBody = body;
      if (!body || body.length === 0) {
        done(null, {});
        return;
      }
      try {
        done(null, JSON.parse(body.toString('utf8')));
      } catch (err) {
        done(err instanceof Error ? err : new Error('Invalid JSON payload'));
      }
    },
  );

  // Accept raw image/video/PDF binary payloads on /media/:id/content without CORS preflight failures to S3
  fastifyInstance.addContentTypeParser(
    /^image\/|^video\/|^application\/pdf|^application\/octet-stream/,
    { parseAs: 'buffer' },
    (
      _req: unknown,
      body: Buffer,
      done: (err: Error | null, body?: Buffer) => void,
    ) => {
      done(null, body);
    },
  );

  const logger = app.get(Logger);
  app.useLogger(logger);

  const config = app.get(ConfigService);
  const port = config.get<number>('PORT', 3000);
  const apiPrefix = config.get<string>('API_PREFIX', 'api/v1');
  const corsOrigins = config
    .get<string>('CORS_ORIGINS', 'http://localhost:3000')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);

  await app.register(fastifyCompress, {
    global: true,
    threshold: 1024,
  });

  await app.register(fastifyHelmet, {
    crossOriginResourcePolicy: { policy: 'cross-origin' },
    contentSecurityPolicy: {
      directives: {
        defaultSrc: ["'self'"],
        styleSrc: ["'self'", "'unsafe-inline'"],
        imgSrc: ["'self'", 'data:', 'validator.swagger.io'],
        scriptSrc: ["'self'", "https: 'unsafe-inline'"],
      },
    },
  });

  const nodeEnv = config.get<string>('NODE_ENV', 'development');
  await app.register(fastifyCors, {
    origin: (origin, callback) => {
      if (!origin) return callback(null, true);
      if (
        nodeEnv === 'development' &&
        /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)
      ) {
        return callback(null, true);
      }
      if (corsOrigins.includes(origin)) {
        return callback(null, true);
      }
      return callback(new Error('Origin not allowed by CORS'), false);
    },
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  });

  // Prefix all domain APIs with /api/v1 while keeping /health/* at root
  app.setGlobalPrefix(apiPrefix, {
    exclude: [
      { path: 'health/live', method: RequestMethod.GET },
      { path: 'health/ready', method: RequestMethod.GET },
    ],
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: {
        enableImplicitConversion: true,
      },
    }),
  );

  // OpenAPI 3.1 / Swagger documentation (Backend Part 5 p. 16; toggleable in production via SWAGGER_ENABLED)
  if (config.get<string>('SWAGGER_ENABLED', 'true') !== 'false') {
    const swaggerConfig = new DocumentBuilder()
      .setTitle('ULVENIK Platform API')
      .setDescription(
        'Unified offline-first REST API powering ULVENIK Mobile (iOS/Android), Desktop, Web, and Admin Portal.',
      )
      .setVersion('1.0.0')
      .addBearerAuth(
        {
          type: 'http',
          scheme: 'bearer',
          bearerFormat: 'JWT',
          description: 'Access token obtained from /api/v1/auth/login',
        },
        'access-token',
      )
      .build();

    const document = SwaggerModule.createDocument(app, swaggerConfig);
    SwaggerModule.setup('docs', app, document, {
      swaggerOptions: {
        persistAuthorization: true,
      },
    });
  }

  app.enableShutdownHooks();

  if (config.get<string>('ENABLE_IN_PROCESS_WORKERS', 'false') === 'true') {
    app.get(WorkersService).startAllWorkers();
    logger.log('Started BullMQ background workers in-process inside API server');
  }

  await app.listen(port, '0.0.0.0');
  logger.log(
    `ULVENIK API running on http://localhost:${port}/${apiPrefix} (Health: http://localhost:${port}/health/live)`,
  );
}

bootstrap();
