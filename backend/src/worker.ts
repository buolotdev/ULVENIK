import { NestFactory } from '@nestjs/core';
import { Logger } from 'nestjs-pino';
import { AppModule } from './app.module';
import { WorkersService } from './modules/workers/workers.service';

/**
 * Dedicated standalone background worker entrypoint.
 * Allows API containers and Worker containers to scale independently in Docker/AWS ECS.
 */
async function bootstrapWorker() {
  const app = await NestFactory.createApplicationContext(AppModule, {
    bufferLogs: true,
  });
  const logger = app.get(Logger);
  app.useLogger(logger);

  const workersService = app.get(WorkersService);
  workersService.startAllWorkers();

  app.enableShutdownHooks();
  logger.log('ULVENIK standalone worker process is running');
}

bootstrapWorker();
