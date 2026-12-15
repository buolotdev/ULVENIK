import { ForbiddenException, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { HealthController } from './health.controller';
import { HealthService, ReadinessReport } from './health.service';

describe('HealthController', () => {
  const makeConfig = (values: Record<string, string>) =>
    ({
      get: (key: string, fallback = '') => values[key] ?? fallback,
    }) as unknown as ConfigService;

  it('returns liveness status without authentication', () => {
    const mockHealthService = {
      getLiveness: jest.fn().mockReturnValue({
        status: 'alive',
        service: 'ULVENIK API',
        uptime_seconds: 5,
      }),
    } as unknown as HealthService;

    const controller = new HealthController(
      mockHealthService,
      makeConfig({ NODE_ENV: 'production' }),
    );

    expect(controller.live()).toEqual({
      status: 'alive',
      service: 'ULVENIK API',
      uptime_seconds: 5,
    });
  });

  it('rejects /health/ready without valid token in production', async () => {
    const mockHealthService = {
      getReadiness: jest.fn(),
    } as unknown as HealthService;

    const controller = new HealthController(
      mockHealthService,
      makeConfig({
        NODE_ENV: 'production',
        HEALTH_READY_TOKEN: 'secret-token',
      }),
    );

    await expect(controller.ready('wrong-token')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('returns readiness report when all dependencies are up', async () => {
    const report: ReadinessReport = {
      status: 'ready',
      environment: 'development',
      uptime_seconds: 12,
      checks: {
        database: 'up',
        redis: 'up',
        object_storage: 'up',
        auth_service: 'up',
        sync_service: 'up',
        worker_queue: 'up',
      },
    };
    const mockHealthService = {
      getReadiness: jest.fn().mockResolvedValue(report),
    } as unknown as HealthService;

    const controller = new HealthController(
      mockHealthService,
      makeConfig({ NODE_ENV: 'development' }),
    );

    await expect(controller.ready()).resolves.toEqual(report);
  });

  it('throws 503 when any dependency is down', async () => {
    const report: ReadinessReport = {
      status: 'degraded',
      environment: 'development',
      uptime_seconds: 12,
      checks: {
        database: 'down',
        redis: 'up',
        object_storage: 'up',
        auth_service: 'degraded',
        sync_service: 'degraded',
        worker_queue: 'up',
      },
    };
    const mockHealthService = {
      getReadiness: jest.fn().mockResolvedValue(report),
    } as unknown as HealthService;

    const controller = new HealthController(
      mockHealthService,
      makeConfig({ NODE_ENV: 'development' }),
    );

    await expect(controller.ready()).rejects.toThrow(
      ServiceUnavailableException,
    );
  });
});
