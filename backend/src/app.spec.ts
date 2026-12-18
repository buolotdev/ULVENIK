import { RequestMethod, ValidationPipe } from '@nestjs/common';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { Test } from '@nestjs/testing';
import { AppModule } from './app.module';
import { PrismaService } from './database/prisma.service';

describe('ULVENIK API Bootstrap & Envelopes', () => {
  let app: NestFastifyApplication;

  beforeAll(async () => {
    process.env.DATABASE_URL =
      process.env.DATABASE_URL ||
      'postgresql://ulvenik:ulvenik@localhost:5432/ulvenik_test?schema=public';
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(PrismaService)
      .useValue({
        onModuleInit: jest.fn(),
        onModuleDestroy: jest.fn(),
        isHealthy: jest.fn().mockResolvedValue(true),
      })
      .compile();

    app = moduleRef.createNestApplication<NestFastifyApplication>(
      new FastifyAdapter(),
      { rawBody: true },
    );

    app
      .getHttpAdapter()
      .getInstance()
      .addContentTypeParser(
        /^image\/|^video\/|^application\/pdf|^application\/octet-stream/,
        { parseAs: 'buffer' },
        (_req: unknown, body: Buffer, done: (err: Error | null, body?: Buffer) => void) => {
          done(null, body);
        },
      );

    app.setGlobalPrefix('api/v1', {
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
      }),
    );

    await app.init();
    await app.getHttpAdapter().getInstance().ready();
  });

  afterAll(async () => {
    if (app) {
      await app.close();
    }
  });

  it('GET /health/live returns standard success envelope', async () => {
    const res = await app.inject({
      method: 'GET',
      url: '/health/live',
    });

    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.success).toBe(true);
    expect(body.data.status).toBe('alive');
    expect(typeof body.timestamp).toBe('string');
  });

  it('GET /api/v1/unknown returns sanitized standard error envelope', async () => {
    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/unknown-endpoint',
    });

    expect(res.statusCode).toBe(404);
    const body = res.json();
    expect(body.success).toBe(false);
    expect(body.error_code).toBe('NOT_FOUND');
    expect(typeof body.developer_error_id).toBe('string');
    expect(typeof body.timestamp).toBe('string');
    expect(body.stack).toBeUndefined();
  });

  it('GET /api/v1/users/me rejects unauthenticated requests with 401 AUTH_TOKEN_MISSING', async () => {
    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/users/me',
    });

    expect(res.statusCode).toBe(401);
    const body = res.json();
    expect(body.success).toBe(false);
    expect(body.error_code).toBe('AUTH_TOKEN_MISSING');
    expect(typeof body.developer_error_id).toBe('string');
  });

  it('generates OpenAPI document for /api/v1 and /health endpoints', () => {
    const swaggerConfig = new DocumentBuilder()
      .setTitle('ULVENIK Platform API')
      .setVersion('1.0.0')
      .build();
    const doc = SwaggerModule.createDocument(app, swaggerConfig);

    expect(doc.info.title).toBe('ULVENIK Platform API');
    expect(doc.paths['/health/live']).toBeDefined();
    expect(doc.paths['/health/ready']).toBeDefined();
    expect(doc.paths['/api/v1/auth/register']).toBeDefined();
    expect(doc.paths['/api/v1/auth/login']).toBeDefined();
    expect(doc.paths['/api/v1/auth/devices']).toBeDefined();
    expect(doc.paths['/api/v1/auth/2fa/setup']).toBeDefined();
    expect(doc.paths['/api/v1/users/me']).toBeDefined();
    expect(doc.paths['/api/v1/dogs']).toBeDefined();
    expect(doc.paths['/api/v1/library']).toBeDefined();
    expect(doc.paths['/api/v1/training/skills']).toBeDefined();
    expect(doc.paths['/api/v1/training/sc-activities']).toBeDefined();
    expect(doc.paths['/api/v1/sessions']).toBeDefined();
    expect(doc.paths['/api/v1/health/records']).toBeDefined();
    expect(doc.paths['/api/v1/health/reminders']).toBeDefined();
    expect(doc.paths['/api/v1/goals']).toBeDefined();
    expect(doc.paths['/api/v1/timeline']).toBeDefined();
    expect(doc.paths['/api/v1/timeline/milestones']).toBeDefined();
    expect(doc.paths['/api/v1/notifications']).toBeDefined();
    expect(doc.paths['/api/v1/sync/push']).toBeDefined();
    expect(doc.paths['/api/v1/sync/pull']).toBeDefined();
    expect(doc.paths['/api/v1/sync/conflicts']).toBeDefined();
    expect(doc.paths['/api/v1/sync/status']).toBeDefined();
    expect(doc.paths['/api/v1/media/uploads/initiate']).toBeDefined();
    expect(doc.paths['/api/v1/media']).toBeDefined();
    expect(doc.paths['/api/v1/exports']).toBeDefined();
    expect(doc.paths['/api/v1/trainer/clients']).toBeDefined();
    expect(doc.paths['/api/v1/sports']).toBeDefined();
    expect(doc.paths['/api/v1/sports/competitions']).toBeDefined();
    expect(doc.paths['/api/v1/search']).toBeDefined();
    expect(doc.paths['/api/v1/statistics/summary']).toBeDefined();
    expect(doc.paths['/api/v1/subscriptions/status']).toBeDefined();
    expect(doc.paths['/api/v1/feature-flags']).toBeDefined();
    expect(doc.paths['/api/v1/admin/system-overview']).toBeDefined();
  });
});
