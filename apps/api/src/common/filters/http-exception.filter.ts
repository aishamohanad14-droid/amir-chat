import {
  ArgumentsHost,
  Catch,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { BaseExceptionFilter } from '@nestjs/core';

export interface ApiErrorEnvelope {
  statusCode: number;
  code: string;
  message: string;
  correlationId: string;
  timestamp: string;
  path: string;
  validationErrors?: ValidationErrorDetail[];
}

export interface ValidationErrorDetail {
  field: string;
  code: string;
  message: string;
}

const MAX_ERROR_PATH_LENGTH = 512;
const MAX_VALIDATION_ERRORS = 20;
const MAX_VALIDATION_FIELD_LENGTH = 64;
const MAX_VALIDATION_MESSAGE_LENGTH = 160;

@Catch()
export class HttpExceptionFilter extends BaseExceptionFilter {
  private readonly logger = new Logger(HttpExceptionFilter.name);

  override catch(exception: unknown, host: ArgumentsHost): void {
    const context = host.switchToHttp();
    const response = context.getResponse();
    const request = context.getRequest<{
      correlationId?: string;
      method?: string;
      originalUrl?: string;
      url?: string;
      path?: string;
      route?: { path?: string };
    }>();
    const statusCode =
      exception instanceof HttpException
        ? exception.getStatus()
        : HttpStatus.INTERNAL_SERVER_ERROR;
    const path = getSafeErrorPath(request);
    const safeCorrelationId = request.correlationId ?? 'unknown';
    const { code, message, validationErrors } = this.getSafeExceptionDetails(
      exception,
      statusCode,
    );

    const envelope: ApiErrorEnvelope = {
      statusCode,
      code,
      message,
      correlationId: safeCorrelationId,
      timestamp: new Date().toISOString(),
      path,
      ...(validationErrors ? { validationErrors } : {}),
    };

    this.logger.warn(
      JSON.stringify({
        event: 'http_error',
        statusCode,
        code,
        correlationId: safeCorrelationId,
        method: request.method ?? 'UNKNOWN',
        path,
      }),
    );

    if (statusCode >= HttpStatus.INTERNAL_SERVER_ERROR) {
      this.logger.error(
        JSON.stringify({
          event: 'unhandled_http_error',
          code,
          correlationId: safeCorrelationId,
          method: request.method ?? 'UNKNOWN',
          path,
        }),
      );
    }

    response.status(statusCode).json(envelope);
  }

  private getSafeExceptionDetails(
    exception: unknown,
    statusCode: number,
  ): {
    code: string;
    message: string;
    validationErrors?: ValidationErrorDetail[];
  } {
    if (!(exception instanceof HttpException)) {
      return {
        code: 'INTERNAL_ERROR',
        message: 'An unexpected error occurred.',
      };
    }

    if (statusCode === HttpStatus.BAD_REQUEST) {
      const nested = exception.getResponse();
      if (typeof nested === 'object' && nested !== null) {
        const response = nested as { message?: unknown };
        if (Array.isArray(response.message)) {
          const validationErrors = this.mapValidationErrors(response.message);
          if (validationErrors.length > 0) {
            return {
              code: 'VALIDATION_ERROR',
              message: 'Validation failed.',
              validationErrors,
            };
          }
        }
      }
      return {
        code: 'VALIDATION_ERROR',
        message: 'Validation failed.',
      };
    }

    if (statusCode === HttpStatus.CONFLICT) {
      const nested = exception.getResponse();
      if (
        typeof nested === 'object' &&
        nested !== null &&
        'message' in nested &&
        nested.message === 'Handle is already taken'
      ) {
        return {
          code: 'HANDLE_TAKEN',
          message: 'That handle is already in use. Choose another.',
        };
      }
      return {
        code: 'CONFLICT',
        message: 'The request conflicts with existing data.',
      };
    }

    const codes: Record<number, { code: string; message: string }> = {
      [HttpStatus.UNAUTHORIZED]: {
        code: 'UNAUTHORIZED',
        message: 'Authentication is required.',
      },
      [HttpStatus.FORBIDDEN]: {
        code: 'FORBIDDEN',
        message: 'Access is forbidden.',
      },
      [HttpStatus.NOT_FOUND]: {
        code: 'NOT_FOUND',
        message: 'Resource not found.',
      },
      [HttpStatus.TOO_MANY_REQUESTS]: {
        code: 'RATE_LIMITED',
        message: 'Too many requests.',
      },
    };

    return (
      codes[statusCode] ?? {
        code: 'HTTP_ERROR',
        message: 'Request could not be completed.',
      }
    );
  }

  private mapValidationErrors(value: unknown): ValidationErrorDetail[] {
    if (!Array.isArray(value)) {
      return [];
    }

    const errors: ValidationErrorDetail[] = [];
    for (const item of value.slice(0, MAX_VALIDATION_ERRORS)) {
      if (typeof item !== 'string') {
        continue;
      }

      const match = item.match(/^([A-Za-z_][A-Za-z0-9_.-]{0,63})\s+(.+)$/);
      if (!match) {
        continue;
      }

      const field = match[1].slice(0, MAX_VALIDATION_FIELD_LENGTH);
      if (
        /(internal|database|prisma|token|secret|cookie|authorization)/i.test(
          field,
        )
      ) {
        continue;
      }
      let code = 'INVALID_VALUE';
      let message = 'Invalid value.';

      if (field === 'handle' && /must match/i.test(match[2])) {
        code = 'INVALID_HANDLE';
        message =
          'Use 2-30 letters, numbers, underscores, periods, or hyphens. The @ prefix is optional.';
      } else if (
        field === 'displayName' &&
        /must be (longer|shorter)/i.test(match[2])
      ) {
        code = 'INVALID_LENGTH';
        message = 'Display name must be between 2 and 60 characters.';
      } else if (
        field === 'password' &&
        /must be (longer|shorter)/i.test(match[2])
      ) {
        code = 'INVALID_LENGTH';
        message = 'Password must be between 8 and 256 characters.';
      } else if (/must be a string/i.test(match[2])) {
        code = 'INVALID_TYPE';
        message = 'Must be a string.';
      } else if (/should not be empty|required/i.test(match[2])) {
        code = 'REQUIRED';
        message = 'A value is required.';
      } else if (
        /must be (an |a )?(email|integer|number|url)/i.test(match[2])
      ) {
        code = 'INVALID_FORMAT';
        message = 'Invalid format.';
      }

      errors.push({
        field,
        code,
        message: message.slice(0, MAX_VALIDATION_MESSAGE_LENGTH),
      });
    }
    return errors;
  }
}

function getSafeErrorPath(request: {
  route?: { path?: string };
  path?: string;
  originalUrl?: string;
  url?: string;
}): string {
  const routePath =
    typeof request.route?.path === 'string' ? request.route.path : undefined;
  if (routePath && routePath.startsWith('/') && !routePath.includes('*')) {
    return routePath.slice(0, MAX_ERROR_PATH_LENGTH);
  }

  const candidate =
    typeof request.originalUrl === 'string'
      ? request.originalUrl
      : typeof request.path === 'string'
        ? request.path
        : (request.url ?? '');
  const withoutQuery = candidate.split('?')[0].split('#')[0];
  const normalized = withoutQuery.trim() || '/';
  return normalized.slice(0, MAX_ERROR_PATH_LENGTH);
}
