import {
  ArgumentsHost,
  BadRequestException,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import type { Response } from 'express';

/**
 * Every error the API returns has this shape. `message` is plain language the
 * app can show as-is; `code` is stable for the app to branch on.
 */
export interface ApiErrorBody {
  error: {
    code: string;
    message: string;
    fields?: Record<string, string>;
    retryAfterSec?: number;
  };
}

export class ApiError extends HttpException {
  constructor(
    status: HttpStatus,
    readonly code: string,
    message: string,
    readonly extra: {
      fields?: Record<string, string>;
      retryAfterSec?: number;
    } = {},
  ) {
    super(message, status);
  }
}

export const tooMany = (message: string, retryAfterSec: number) =>
  new ApiError(HttpStatus.TOO_MANY_REQUESTS, 'RATE_LIMITED', message, {
    retryAfterSec,
  });

@Catch()
export class ApiErrorFilter implements ExceptionFilter {
  private readonly log = new Logger('Error');

  catch(exception: unknown, host: ArgumentsHost) {
    const res = host.switchToHttp().getResponse<Response>();
    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let body: ApiErrorBody = {
      error: {
        code: 'INTERNAL',
        message: 'Something went wrong. Please try again.',
      },
    };

    if (exception instanceof ApiError) {
      status = exception.getStatus();
      body = {
        error: {
          code: exception.code,
          message: exception.message,
          ...exception.extra,
        },
      };
      if (exception.extra.retryAfterSec)
        res.setHeader('Retry-After', String(exception.extra.retryAfterSec));
    } else if (exception instanceof BadRequestException) {
      status = HttpStatus.BAD_REQUEST;
      const r = exception.getResponse() as { message?: string | string[] };
      const messages = Array.isArray(r.message)
        ? r.message
        : [r.message ?? 'Check what you entered.'];
      body = {
        error: {
          code: 'VALIDATION',
          message: messages[0] ?? 'Check what you entered.',
        },
      };
    } else if (exception instanceof HttpException) {
      status = exception.getStatus();
      const code =
        status === HttpStatus.NOT_FOUND
          ? 'NOT_FOUND'
          : status === HttpStatus.UNAUTHORIZED
            ? 'UNAUTHORIZED'
            : `HTTP_${status}`;
      const message =
        status === HttpStatus.NOT_FOUND ? 'Not found.' : exception.message;
      body = { error: { code, message } };
    } else {
      // Never log request bodies: they can hold phone numbers or codes.
      this.log.error(
        exception instanceof Error
          ? (exception.stack ?? exception.message)
          : String(exception),
      );
    }
    res.status(status).json(body);
  }
}
