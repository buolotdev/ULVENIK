import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';

export interface ApiSuccessEnvelope<T> {
  success: true;
  data: T;
  timestamp: string;
  record_version?: number;
}

/**
 * Standard API success envelope (Backend Part 5 p. 10).
 * Always includes `success`, `data`, UTC ISO-8601 `timestamp`,
 * and top-level `record_version` when present on the returned record.
 */
@Injectable()
export class ResponseEnvelopeInterceptor<T>
  implements NestInterceptor<T, ApiSuccessEnvelope<T>>
{
  intercept(
    _context: ExecutionContext,
    next: CallHandler<T>,
  ): Observable<ApiSuccessEnvelope<T>> {
    return next.handle().pipe(
      map((payload) => {
        if (
          payload &&
          typeof payload === 'object' &&
          'success' in payload &&
          'timestamp' in payload
        ) {
          return payload as unknown as ApiSuccessEnvelope<T>;
        }

        const recordVersion =
          payload &&
          typeof payload === 'object' &&
          'recordVersion' in payload &&
          typeof (payload as Record<string, unknown>).recordVersion === 'number'
            ? ((payload as Record<string, unknown>).recordVersion as number)
            : payload &&
                typeof payload === 'object' &&
                'record_version' in payload &&
                typeof (payload as Record<string, unknown>).record_version ===
                  'number'
              ? ((payload as Record<string, unknown>).record_version as number)
              : undefined;

        const envelope: ApiSuccessEnvelope<T> = {
          success: true,
          data: payload,
          timestamp: new Date().toISOString(),
        };

        if (recordVersion !== undefined) {
          envelope.record_version = recordVersion;
        }

        return envelope;
      }),
    );
  }
}
