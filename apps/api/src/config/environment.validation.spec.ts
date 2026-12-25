import { describe, expect, it } from 'vitest';
import {
  EnvironmentValidationError,
  parseCorsOrigins,
  selectDatabaseUrl,
  validateEnvironment,
  validateTestDatabaseEnvironment,
} from './environment.validation.js';

describe('validateEnvironment', () => {
  it('accepts valid development defaults', () => {
    const config = validateEnvironment({
      NODE_ENV: 'development',
      API_PORT: '3001',
    });
    expect(config.apiHost).toBe('127.0.0.1');
    expect(config.apiPort).toBe(3001);
    expect(config.trustLocalProxy).toBe(false);
    expect(config.corsOrigins).toContain('http://localhost:3000');
    expect(config.corsOrigins).toContain('http://localhost:3002');
  });

  it('accepts development LAN and wildcard bind hosts only in development', () => {
    expect(
      validateEnvironment({
        NODE_ENV: 'development',
        API_HOST: '127.0.0.1',
      }).apiHost,
    ).toBe('127.0.0.1');

    expect(
      validateEnvironment({
        NODE_ENV: 'development',
        API_HOST: '192.168.1.16',
      }).apiHost,
    ).toBe('192.168.1.16');

    expect(
      validateEnvironment({
        NODE_ENV: 'development',
        API_HOST: '0.0.0.0',
      }).apiHost,
    ).toBe('0.0.0.0');

    for (const API_HOST of [
      '::',
      'localhost',
      '192.168.1.256',
      '172.15.0.1',
      '8.8.8.8',
    ]) {
      expect(() =>
        validateEnvironment({
          NODE_ENV: 'development',
          API_HOST,
        }),
      ).toThrow(EnvironmentValidationError);
    }

    expect(() =>
      validateEnvironment({
        NODE_ENV: 'production',
        API_HOST: '0.0.0.0',
        DATABASE_URL: 'postgresql://localhost/amir_chat',
        REDIS_URL: 'redis://localhost:6379',
        CORS_ORIGINS: 'https://example.com',
      }),
    ).toThrow(EnvironmentValidationError);

    expect(() =>
      validateEnvironment({
        NODE_ENV: 'production',
        API_HOST: '192.168.1.16',
        DATABASE_URL: 'postgresql://localhost/amir_chat',
        REDIS_URL: 'redis://localhost:6379',
        CORS_ORIGINS: 'https://example.com',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('rejects invalid API_PORT', () => {
    expect(() =>
      validateEnvironment({
        NODE_ENV: 'development',
        API_PORT: 'not-a-port',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('only enables reverse-proxy address trust for an explicit boolean setting', () => {
    expect(
      validateEnvironment({
        NODE_ENV: 'development',
        TRUST_LOCAL_PROXY: 'true',
      }).trustLocalProxy,
    ).toBe(true);

    expect(() =>
      validateEnvironment({
        NODE_ENV: 'development',
        TRUST_LOCAL_PROXY: '1',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('requires CORS_ORIGINS in production', () => {
    expect(() =>
      validateEnvironment({
        NODE_ENV: 'production',
        DATABASE_URL: 'postgresql://localhost/amir_chat',
        REDIS_URL: 'redis://localhost:6379',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('rejects wildcard and path CORS origins', () => {
    expect(() => parseCorsOrigins('https://*.example.com')).toThrow(
      EnvironmentValidationError,
    );
    expect(() => parseCorsOrigins('https://example.com/admin')).toThrow(
      EnvironmentValidationError,
    );
  });

  it('normalizes valid CORS origins', () => {
    expect(
      parseCorsOrigins(' https://example.com ,https://admin.example.com '),
    ).toEqual(['https://example.com', 'https://admin.example.com']);
  });

  it('rejects invalid database and Redis URLs', () => {
    expect(() =>
      validateEnvironment({
        NODE_ENV: 'test',
        DATABASE_URL: 'unknown://database',
      }),
    ).toThrow(EnvironmentValidationError);
    expect(() =>
      validateEnvironment({
        NODE_ENV: 'test',
        REDIS_URL: 'not-a-redis-url',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('requires exact test mode and rejects generic service URLs', () => {
    for (const NODE_ENV of [
      undefined,
      'development',
      'production',
      'invalid',
      'TEST',
    ]) {
      expect(() => validateTestDatabaseEnvironment({ NODE_ENV })).toThrow(
        EnvironmentValidationError,
      );
    }
    expect(() =>
      validateTestDatabaseEnvironment({
        NODE_ENV: 'test',
        DATABASE_URL: 'postgresql://placeholder_user@localhost/amir_chat',
      }),
    ).toThrow(EnvironmentValidationError);
    expect(() =>
      validateTestDatabaseEnvironment({
        NODE_ENV: 'test',
        REDIS_URL: 'redis://localhost:6379',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('selects only the validated integration URL in test mode', () => {
    const runId = `amir-b0-${'a'.repeat(32)}`;
    const environment = {
      NODE_ENV: 'test',
      TEST_RUN_ID: runId,
      TEST_DATABASE_NAME: `b0_${'a'.repeat(32)}`,
      TEST_DATABASE_URL: `postgresql://b0_test_app:ephemeral@postgres:5432/b0_${'a'.repeat(32)}`,
    };
    expect(selectDatabaseUrl(environment)).toBe(environment.TEST_DATABASE_URL);
    expect(() =>
      selectDatabaseUrl({
        ...environment,
        TEST_DATABASE_URL: undefined,
        DATABASE_URL: 'postgresql://localhost/amir_chat',
      }),
    ).toThrow(EnvironmentValidationError);
    expect(() =>
      selectDatabaseUrl({
        ...environment,
        NODE_ENV: 'TEST',
        DATABASE_URL: 'postgresql://localhost/amir_chat',
      }),
    ).toThrow(EnvironmentValidationError);
  });

  it('rejects unsafe integration URL targets without exposing credentials', () => {
    const runId = `amir-b0-${'b'.repeat(32)}`;
    const base = {
      NODE_ENV: 'test',
      TEST_RUN_ID: runId,
      TEST_DATABASE_NAME: `b0_${'b'.repeat(32)}`,
    };
    const unsafeUrls = [
      'not-a-url',
      `mysql://b0_test_app:secret@postgres:5432/b0_${'b'.repeat(32)}`,
      `postgresql://b0_test_app:secret@localhost:5432/b0_${'b'.repeat(32)}`,
      `postgresql://b0_test_app:secret@postgres:5433/b0_${'b'.repeat(32)}`,
      `postgresql://b0_test_app:secret@postgres:5432/amir_chat`,
      `postgresql://b0_bootstrap:secret@postgres:5432/b0_${'b'.repeat(32)}`,
    ];
    for (const TEST_DATABASE_URL of unsafeUrls) {
      try {
        validateTestDatabaseEnvironment({
          ...base,
          TEST_DATABASE_URL,
        });
        throw new Error('Expected unsafe URL to be rejected');
      } catch (error) {
        expect(error).toBeInstanceOf(EnvironmentValidationError);
        expect(String(error)).not.toContain('secret');
      }
    }
  });

  it('rejects Redis integration in B0', () => {
    expect(() =>
      validateTestDatabaseEnvironment({
        NODE_ENV: 'test',
        TEST_RUN_ID: `amir-b0-${'c'.repeat(32)}`,
        TEST_DATABASE_NAME: `b0_${'c'.repeat(32)}`,
        TEST_DATABASE_URL: `postgresql://b0_test_app:ephemeral@postgres:5432/b0_${'c'.repeat(32)}`,
        TEST_REDIS_URL: 'redis://redis:6379',
      }),
    ).toThrow(EnvironmentValidationError);
  });
});
