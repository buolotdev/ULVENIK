import {
  Controller,
  ForbiddenException,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ApiHeader, ApiOperation, ApiTags } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import { Public } from '../../common/auth/public.decorator';
import { HealthService } from './health.service';

@ApiTags('System Health')
@Public()
@SkipThrottle()
@Controller('health')
export class HealthController {
  constructor(
    private readonly healthService: HealthService,
    private readonly config: ConfigService,
  ) {}

  @Get('live')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Unauthenticated liveness probe',
    description: 'Confirms the API process is alive for load balancers and orchestrators.',
  })
  live() {
    return this.healthService.getLiveness();
  }

  @Get('ready')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Restricted readiness probe',
    description:
      'Probes PostgreSQL, Redis, and private Object Storage connectivity without exposing secrets. Requires x-health-token outside development.',
  })
  @ApiHeader({
    name: 'x-health-token',
    required: false,
    description: 'Internal probe token required in staging and production.',
  })
  async ready(@Headers('x-health-token') token?: string) {
    const nodeEnv = this.config.get<string>('NODE_ENV', 'development');
    const expectedToken = this.config.get<string>('HEALTH_READY_TOKEN', '');

    if (nodeEnv !== 'development' && (!expectedToken || token !== expectedToken)) {
      throw new ForbiddenException({
        error_code: 'HEALTH_PROBE_FORBIDDEN',
        message: 'Readiness probe requires a valid internal health token.',
      });
    }

    const report = await this.healthService.getReadiness();
    if (report.status !== 'ready') {
      throw new ServiceUnavailableException({
        error_code: 'SYSTEM_NOT_READY',
        message: 'One or more required backend dependencies are unavailable.',
        checks: report.checks,
      });
    }

    return report;
  }
}
