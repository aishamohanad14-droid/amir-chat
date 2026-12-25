import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { PrismaService } from './prisma.service.js';
import { RedisService } from './redis.service.js';

const variableNames = [
  'NODE_ENV',
  'DATABASE_URL',
  'REDIS_URL',
  'TEST_DATABASE_URL',
  'TEST_RUN_ID',
  'TEST_DATABASE_NAME',
  'TEST_REDIS_URL',
] as const;
const originalValues = new Map<string, string | undefined>();

describe('database providers in test mode', () => {
  beforeEach(() => {
    originalValues.clear();
    for (const name of variableNames) {
      originalValues.set(name, process.env[name]);
      delete process.env[name];
    }
    process.env.NODE_ENV = 'test';
  });

  afterEach(() => {
    for (const name of variableNames) {
      const value = originalValues.get(name);
      if (value === undefined) {
        delete process.env[name];
      } else {
        process.env[name] = value;
      }
    }
  });

  it('refuses Prisma construction without an explicit isolated test target', () => {
    process.env.TEST_RUN_ID = `amir-b0-${'a'.repeat(32)}`;
    process.env.TEST_DATABASE_NAME = `b0_${'a'.repeat(32)}`;
    expect(() => new PrismaService()).toThrow('TEST_DATABASE_URL is required');
  });

  it('refuses Redis construction so unit and mocked E2E tests must override it', () => {
    expect(() => new RedisService()).toThrow(
      'RedisService is disabled in test mode',
    );
  });
});
