import { describe, expect, it } from 'vitest';
import { HttpExceptionFilter } from './http-exception.filter.js';
import {
  ArgumentsHost,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';

function createHost(
  exception: unknown,
  originalUrl = '/api/example',
  routePath?: string,
) {
  let body: Record<string, unknown> | undefined;
  let statusCode = 200;
  const request = {
    correlationId: 'safe-request-1',
    method: 'GET',
    originalUrl,
    path: originalUrl.split('?')[0].split('#')[0],
    ...(routePath ? { route: { path: routePath } } : {}),
  };
  const response = {
    status(code: number) {
      statusCode = code;
      return this;
    },
    json(value: Record<string, unknown>) {
      body = value;
    },
  };
  const host = {
    switchToHttp: () => ({
      getResponse: () => response,
      getRequest: () => request,
    }),
  } as unknown as ArgumentsHost;

  new HttpExceptionFilter().catch(exception, host);
  return { body, statusCode };
}

describe('HttpExceptionFilter', () => {
  it('maps validation and bad requests to a safe envelope', () => {
    const result = createHost(
      new BadRequestException({
        message: ['name must be a string'],
        stack: 'do-not-expose',
        databaseUrl: 'do-not-expose',
      }),
    );
    expect(result.statusCode).toBe(400);
    expect(result.body?.code).toBe('VALIDATION_ERROR');
    expect(result.body?.correlationId).toBe('safe-request-1');
    expect(JSON.stringify(result.body)).not.toContain('do-not-expose');
  });

  it('returns safe, field-specific registration validation details', () => {
    const result = createHost(
      new BadRequestException({
        message: [
          'handle must match /^@[a-zA-Z0-9_.-]{2,30}$/ regular expression',
          'displayName must be longer than or equal to 2 characters',
          'password must be shorter than or equal to 256 characters',
        ],
      }),
    );
    const envelope = result.body as
      | { validationErrors?: Array<{ field: string; message: string }> }
      | undefined;

    expect(envelope?.validationErrors).toEqual([
      {
        field: 'handle',
        code: 'INVALID_HANDLE',
        message:
          'Use 2-30 letters, numbers, underscores, periods, or hyphens. The @ prefix is optional.',
      },
      {
        field: 'displayName',
        code: 'INVALID_LENGTH',
        message: 'Display name must be between 2 and 60 characters.',
      },
      {
        field: 'password',
        code: 'INVALID_LENGTH',
        message: 'Password must be between 8 and 256 characters.',
      },
    ]);
  });

  it('maps not-found without exposing exception details', () => {
    const result = createHost(
      new NotFoundException({
        message: 'internal record: secret-id',
      }),
    );
    expect(result.statusCode).toBe(404);
    expect(result.body?.code).toBe('NOT_FOUND');
    expect(result.body?.message).toBe('Resource not found.');
  });

  it('maps unknown exceptions without stack traces', () => {
    const result = createHost(
      new Error('postgresql://secret@database/internal'),
    );
    expect(result.statusCode).toBe(500);
    expect(result.body?.code).toBe('INTERNAL_ERROR');
    expect(result.body?.message).toBe('An unexpected error occurred.');
    expect(JSON.stringify(result.body)).not.toContain('postgresql');
  });

  it('does not expose query parameters in public paths', () => {
    const result = createHost(
      new NotFoundException(),
      '/api/example?token=SECRET_TEST_VALUE&password=SECRET_TEST_VALUE',
      '/api/example',
    );
    expect(result.body?.path).toBe('/api/example');
    expect(JSON.stringify(result.body)).not.toContain('SECRET_TEST_VALUE');
  });

  it('does not expose malicious validation payload values', () => {
    const result = createHost(
      new BadRequestException({
        message: [
          'password SECRET_TEST_VALUE',
          'token SECRET_TEST_VALUE',
          'INTERNAL_DTO_FIELD',
          'x'.repeat(5000),
          { nested: 'unexpected' },
          null,
        ],
      }),
    );
    expect(result.statusCode).toBe(400);
    expect(result.body?.code).toBe('VALIDATION_ERROR');
    expect(JSON.stringify(result.body)).not.toContain('SECRET_TEST_VALUE');
    expect(JSON.stringify(result.body)).not.toContain('INTERNAL_DTO_FIELD');
  });

  it('caps validation error count', () => {
    const messages = Array.from(
      { length: 100 },
      (_, index) => `field${index} must be a string`,
    );
    const result = createHost(new BadRequestException({ message: messages }));
    const envelope = result.body as
      | { validationErrors?: unknown[] }
      | undefined;
    expect(envelope?.validationErrors?.length).toBeLessThanOrEqual(20);
  });
});
