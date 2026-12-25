import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  assertServiceFreeTestEnvironment,
  getIntegrationTestEnvironment,
} from './test-environment.js';
import {
  createTestRunId,
  assertHostEnvironment,
  assertSafeProjectResources,
  isValidRunId,
  parseRunnerArgs,
  runVerifiedIntegrationSequence,
  validateTestCounts,
} from '../scripts/run-isolated-tests.mjs';

const inheritedRunVariables = [
  'B0_RUN_ID',
  'TEST_DATABASE_NAME',
  'B0_BOOTSTRAP_PASSWORD',
  'B0_TEST_APP_PASSWORD',
] as const;

describe('test environment isolation', () => {
  it('rejects implicit test mode before the Vitest runner starts', () => {
    const preflightPath = path.resolve(
      process.cwd(),
      'scripts',
      'assert-test-mode.mjs',
    );
    const environment = { ...process.env };
    for (const name of [
      'NODE_ENV',
      'DATABASE_URL',
      'REDIS_URL',
      'TEST_DATABASE_URL',
      'TEST_REDIS_URL',
    ]) {
      delete environment[name];
    }

    const missingMode = spawnSync(process.execPath, [preflightPath], {
      env: environment,
      encoding: 'utf8',
    });
    expect(missingMode.status).toBe(1);
    expect(missingMode.stderr).toContain('NODE_ENV=test exactly');

    const explicitMode = spawnSync(process.execPath, [preflightPath], {
      env: { ...environment, NODE_ENV: 'test' },
      encoding: 'utf8',
    });
    expect(explicitMode.status).toBe(0);
  });

  it('requires exact test mode for service-free suites', () => {
    for (const NODE_ENV of [undefined, 'development', 'production', 'TEST']) {
      expect(() => assertServiceFreeTestEnvironment({ NODE_ENV })).toThrow(
        'NODE_ENV=test',
      );
    }
    expect(() =>
      assertServiceFreeTestEnvironment({ NODE_ENV: 'test' }),
    ).not.toThrow();
  });

  it('rejects every inherited service URL in service-free mode', () => {
    for (const name of [
      'DATABASE_URL',
      'REDIS_URL',
      'TEST_DATABASE_URL',
      'TEST_REDIS_URL',
    ] as const) {
      expect(() =>
        assertServiceFreeTestEnvironment({
          NODE_ENV: 'test',
          [name]: '',
        }),
      ).toThrow(name);
    }
  });

  it.each(inheritedRunVariables)(
    'rejects inherited %s without using its value',
    (name) => {
      expect(() =>
        assertHostEnvironment({
          NODE_ENV: 'test',
          [name]: 'sensitive-test-value',
        }),
      ).toThrowError(
        new Error(`${name} must not be inherited by the host runner`),
      );
    },
  );

  it('rejects all inherited run-specific variables together', () => {
    expect(() =>
      assertHostEnvironment({
        NODE_ENV: 'test',
        B0_RUN_ID: 'inherited-run-id',
        TEST_DATABASE_NAME: 'inherited-database-name',
        B0_BOOTSTRAP_PASSWORD: 'inherited-bootstrap-password',
        B0_TEST_APP_PASSWORD: 'inherited-app-password',
      }),
    ).toThrowError(
      new Error('B0_RUN_ID must not be inherited by the host runner'),
    );
  });

  it('rejects a present but empty run-specific variable', () => {
    expect(() =>
      assertHostEnvironment({ NODE_ENV: 'test', B0_RUN_ID: '' }),
    ).toThrowError(
      new Error('B0_RUN_ID must not be inherited by the host runner'),
    );
  });

  it('allows unrelated host environment variables', () => {
    expect(() =>
      assertHostEnvironment({
        NODE_ENV: 'test',
        CI: 'true',
        PATH: 'C:\\tools',
      }),
    ).not.toThrow();
  });

  it.each([
    'DATABASE_URL',
    'REDIS_URL',
    'TEST_DATABASE_URL',
    'TEST_REDIS_URL',
    'B0_INTEGRATION_CONTAINER',
  ] as const)('continues to reject inherited %s', (name) => {
    expect(() =>
      assertHostEnvironment({
        NODE_ENV: 'test',
        [name]: 'inherited-value',
      }),
    ).toThrow(name);
  });

  it('accepts only the run-specific private PostgreSQL target', () => {
    const runId = `amir-b0-${'d'.repeat(32)}`;
    expect(
      getIntegrationTestEnvironment({
        NODE_ENV: 'test',
        TEST_RUN_ID: runId,
        TEST_DATABASE_NAME: `b0_${'d'.repeat(32)}`,
        TEST_DATABASE_URL: `postgresql://b0_test_app:ephemeral@postgres:5432/b0_${'d'.repeat(32)}`,
      }).databaseName,
    ).toBe(`b0_${'d'.repeat(32)}`);
  });

  it('generates distinct run identities and rejects caller-supplied IDs', () => {
    const first = createTestRunId();
    const second = createTestRunId();
    expect(isValidRunId(first)).toBe(true);
    expect(isValidRunId(second)).toBe(true);
    expect(first).not.toBe(second);
    expect(isValidRunId('')).toBe(false);
    expect(isValidRunId('amir-chat-phase2-test')).toBe(false);
    expect(() => parseRunnerArgs(['--run-id', first])).toThrow();
    expect(() => parseRunnerArgs(['amir-chat-phase2-test'])).toThrow();
  });

  it('refuses cleanup when project resources do not match the run', () => {
    const project = `amir-b0-${'a'.repeat(32)}`;
    expect(() =>
      assertSafeProjectResources(project, {
        containers: ['postgres-id|postgres'],
        volumes: [`${project}_pgdata`],
        networks: [`${project}_test_internal`],
      }),
    ).not.toThrow();
    expect(() =>
      assertSafeProjectResources(project, {
        containers: ['unrelated-id|development-db'],
        volumes: [],
        networks: [],
      }),
    ).toThrow('Refusing cleanup');
    expect(() =>
      assertSafeProjectResources(project, {
        containers: [],
        volumes: ['amir-chat-phase2-test_pgdata'],
        networks: [],
      }),
    ).toThrow('Refusing cleanup');
    expect(() =>
      assertSafeProjectResources(project, {
        containers: [],
        volumes: [],
        networks: ['amir-chat_default'],
      }),
    ).toThrow('Refusing cleanup');
  });

  it('rejects empty or skipped integration test suites', () => {
    expect(() =>
      validateTestCounts({
        numTotalTests: 0,
        numPassedTests: 0,
        numFailedTests: 0,
      }),
    ).toThrow('Integration tests must all execute and pass');
    expect(() =>
      validateTestCounts({
        numTotalTests: 2,
        numPassedTests: 1,
        numFailedTests: 0,
        numPendingTests: 1,
      }),
    ).toThrow('Integration tests must all execute and pass');
    expect(
      validateTestCounts({
        numTotalTests: 1,
        numPassedTests: 1,
        numFailedTests: 0,
      }),
    ).toEqual({ total: 1, passed: 1, failed: 0, skipped: 0 });
  });

  it('never migrates or tests when identity verification fails', async () => {
    const events: string[] = [];
    await expect(
      runVerifiedIntegrationSequence(
        async () => {
          events.push('verify');
          throw new Error('identity mismatch');
        },
        async () => {
          events.push('migrate');
        },
        async () => {
          events.push('test');
        },
      ),
    ).rejects.toThrow('identity mismatch');
    expect(events).toEqual(['verify']);
  });

  it('verifies identity before migration and tests', async () => {
    const events: string[] = [];
    await runVerifiedIntegrationSequence(
      async () => {
        events.push('verify');
      },
      async () => {
        events.push('migrate');
      },
      async () => {
        events.push('test');
      },
    );
    expect(events).toEqual(['verify', 'migrate', 'test']);
  });
});
