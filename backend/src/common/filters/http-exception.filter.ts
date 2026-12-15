import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { FastifyReply, FastifyRequest } from 'fastify';
import { v4 as uuidv4 } from 'uuid';

export interface ApiErrorEnvelope {
  success: false;
  error_code: string;
  message: string;
  developer_error_id: string;
  timestamp: string;
}

/**
 * Global sanitized error handler (Backend Part 5 p. 10 & Part 7 p. 8).
 * Never exposes stack traces, SQL errors, or internal secrets to clients.
 */
@Catch()
export class GlobalHttpExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(GlobalHttpExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<FastifyReply>();
    const request = ctx.getRequest<FastifyRequest>();
    const developerErrorId = uuidv4();
    const timestamp = new Date().toISOString();

    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let errorCode = 'INTERNAL_SERVER_ERROR';
    let message = 'An unexpected error occurred. Please try again later.';

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const res = exception.getResponse();

      if (typeof res === 'string') {
        message = res;
        errorCode = this.statusToErrorCode(status);
      } else if (res && typeof res === 'object') {
        const body = res as Record<string, unknown>;
        errorCode =
          typeof body.error_code === 'string'
            ? body.error_code
            : this.statusToErrorCode(status);

        if (Array.isArray(body.message)) {
          message = body.message.join('; ');
          errorCode = 'VALIDATION_ERROR';
        } else if (typeof body.message === 'string') {
          message = body.message;
        }
      }
    }

    if (status >= 500) {
      this.logger.error(
        {
          developerErrorId,
          method: request.method,
          url: request.url,
          status,
          errorName: exception instanceof Error ? exception.name : 'UnknownError',
          errorMessage:
            exception instanceof Error ? exception.message : 'Non-Error exception',
        },
        'Unhandled server exception',
      );
    } else {
      this.logger.warn({
        developerErrorId,
        method: request.method,
        url: request.url,
        status,
        errorCode,
      });
    }

    const payload: ApiErrorEnvelope = {
      success: false,
      error_code: errorCode,
      message,
      developer_error_id: developerErrorId,
      timestamp,
    };

    response.status(status).send(payload);
  }

  private statusToErrorCode(status: number): string {
    switch (status) {
      case HttpStatus.BAD_REQUEST:
        return 'BAD_REQUEST';
      case HttpStatus.UNAUTHORIZED:
        return 'UNAUTHORIZED';
      case HttpStatus.FORBIDDEN:
        return 'FORBIDDEN';
      case HttpStatus.NOT_FOUND:
        return 'NOT_FOUND';
      case HttpStatus.CONFLICT:
        return 'CONFLICT';
      case HttpStatus.UNPROCESSABLE_ENTITY:
        return 'UNPROCESSABLE_ENTITY';
      case HttpStatus.TOO_MANY_REQUESTS:
        return 'RATE_LIMITED';
      case HttpStatus.SERVICE_UNAVAILABLE:
        return 'SERVICE_UNAVAILABLE';
      default:
        return `HTTP_${status}`;
    }
  }
}
