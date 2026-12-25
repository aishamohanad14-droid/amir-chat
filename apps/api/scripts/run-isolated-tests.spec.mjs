import assert from 'node:assert/strict';
import {
  mkdtempSync,
  readFileSync,
  readdirSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { describe, it } from 'node:test';
import {
  createRunMetadata,
  createTestRunId,
  determineCleanupStatus,
  isEmbeddedRunnerTimeout,
  mayRemoveRunMetadata,
  persistRunState,
  readTestCounts,
  RunCancellation,
  RunnerProcessError,
  runnerExitCode,
  runChildProcess,
  validateTestCounts,
  writeRunMetadata,
} from './run-isolated-tests.mjs';

const expectedFile =
  'test/integration/test-database.identity.integration-spec.ts';

function passingReport(overrides = {}) {
  return {
    numFailedTestSuites: 0,
    numPassedTestSuites: 1,
    numPendingTestSuites: 0,
    numTotalTestSuites: 1,
    numFailedTests: 0,
    numPassedTests: 2,
    numPendingTests: 0,
    numTodoTests: 0,
    numTotalTests: 2,
    success: true,
    testResults: [
      {
        name: `/workspace/apps/api/${expectedFile}`,
        status: 'passed',
        assertionResults: [
          {
            fullName:
              'isolated PostgreSQL identity uses the unique run database and restricted application role',
            status: 'passed',
          },
          {
            fullName:
              'isolated PostgreSQL identity has no PUBLIC CONNECT grants and cannot connect outside this run',
            status: 'passed',
          },
        ],
      },
    ],
    ...overrides,
  };
}

function withTestCount(count) {
  const report = passingReport();
  report.numTotalTests = count;
  report.numPassedTests = count;
  report.testResults[0].assertionResults =
    count === 0
      ? []
      : passingReport().testResults[0].assertionResults.slice(0, count);
  if (count === 0) {
    report.numTotalTestSuites = 0;
    report.numPassedTestSuites = 0;
    report.testResults = [];
  }
  return report;
}

describe('B0 runner test report validation', () => {
  it('accepts exactly two passing tests from the approved file', () => {
    assert.deepEqual(validateTestCounts(passingReport()), {
      total: 2,
      passed: 2,
      failed: 0,
      skipped: 0,
      totalSuites: 1,
      files: [expectedFile],
    });
  });

  it('rejects fewer and more than two tests', () => {
    assert.throws(() => validateTestCounts(withTestCount(1)), /exactly 2/);
    assert.throws(() => validateTestCounts(withTestCount(3)), /exactly 2/);
  });

  it('rejects zero tests', () => {
    assert.throws(() => validateTestCounts(withTestCount(0)), /test files/);
  });

  it('rejects skipped tests', () => {
    const report = passingReport();
    report.numPassedTests = 1;
    report.numPendingTests = 1;
    report.testResults[0].assertionResults = [
      { status: 'passed' },
      { status: 'skipped' },
    ];
    assert.throws(() => validateTestCounts(report), /exactly 2/);
  });

  it('rejects pending and todo tests', () => {
    const pending = passingReport();
    pending.numPassedTests = 1;
    pending.numPendingTests = 1;
    pending.testResults[0].assertionResults[0].status = 'pending';
    assert.throws(() => validateTestCounts(pending), /exactly 2/);

    const todo = passingReport();
    todo.numPassedTests = 1;
    todo.numTodoTests = 1;
    todo.testResults[0].assertionResults[0].status = 'todo';
    assert.throws(() => validateTestCounts(todo), /exactly 2/);
  });

  it('rejects malformed or missing JSON reports', () => {
    const directory = mkdtempSync(
      path.join(os.tmpdir(), 'amir-b0-report-test-'),
    );
    try {
      const reportPath = path.join(directory, 'vitest.json');
      assert.throws(() => readTestCounts(reportPath), /missing or unreadable/);
      writeFileSync(reportPath, '{invalid', 'utf8');
      assert.throws(() => readTestCounts(reportPath), /malformed/);
    } finally {
      rmSync(directory, { recursive: true, force: true });
    }
  });

  it('rejects an unexpected or duplicate integration test file', () => {
    const unexpected = passingReport({
      testResults: [
        {
          name: '/workspace/apps/api/test/integration/unexpected.integration-spec.ts',
          status: 'passed',
          assertionResults: [{ status: 'passed' }, { status: 'passed' }],
        },
      ],
    });
    assert.throws(() => validateTestCounts(unexpected), /test files/);

    const duplicate = passingReport({
      testResults: [
        ...passingReport().testResults,
        ...passingReport().testResults,
      ],
    });
    assert.throws(() => validateTestCounts(duplicate), /test files/);
  });

  it('rejects unexpected or duplicate test cases', () => {
    const unexpected = passingReport();
    unexpected.testResults[0].assertionResults[0].fullName =
      'isolated PostgreSQL identity unexpected case';
    assert.throws(() => validateTestCounts(unexpected), /exactly 2/);

    const duplicate = passingReport();
    duplicate.testResults[0].assertionResults[1].fullName =
      duplicate.testResults[0].assertionResults[0].fullName;
    assert.throws(() => validateTestCounts(duplicate), /exactly 2/);
  });

  it('rejects missing counters and internally inconsistent reports', () => {
    const missingCounter = passingReport();
    delete missingCounter.numTodoTests;
    assert.throws(() => validateTestCounts(missingCounter), /exactly 2/);

    const inconsistent = passingReport();
    inconsistent.testResults[0].assertionResults[0].status = 'failed';
    assert.throws(() => validateTestCounts(inconsistent), /exactly 2/);
  });
});

describe('B0 run metadata and cleanup state', () => {
  it('persists non-secret metadata and append-only lifecycle states', () => {
    const createdAt = new Date('2026-12-08T00:00:00.000Z');
    const metadata = createRunMetadata(createTestRunId(), createdAt);
    try {
      const content = readFileSync(metadata.metadataPath, 'utf8');
      const parsed = JSON.parse(content);
      assert.deepEqual(parsed, {
        taskId: 'B0_TASK_21B',
        runId: metadata.runId,
        projectName: metadata.runId,
        createdAt: createdAt.toISOString(),
      });
      assert.doesNotMatch(content, /password|databaseUrl|token|secret/i);

      const statePath = persistRunState(
        metadata.directory,
        'COMPOSE_STARTING',
        2,
      );
      assert.equal(
        JSON.parse(readFileSync(statePath, 'utf8')).state,
        'COMPOSE_STARTING',
      );
      assert.equal(
        readdirSync(metadata.directory).filter((name) =>
          name.startsWith('state-'),
        ).length,
        2,
      );
      assert.throws(
        () => writeRunMetadata(metadata.directory, metadata.runId, createdAt),
        { code: 'EEXIST' },
      );
    } finally {
      rmSync(metadata.directory, { recursive: true, force: true });
    }
  });

  it('removes metadata only after verified cleanup', () => {
    assert.equal(
      determineCleanupStatus({
        inspectionSucceeded: true,
        ownershipVerified: true,
      }),
      'CLEANUP_VERIFIED',
    );
    assert.equal(
      determineCleanupStatus({
        inspectionSucceeded: true,
        ownershipVerified: true,
        cleanupAttempted: true,
        cleanupSucceeded: false,
      }),
      'CLEANUP_FAILED',
    );
    assert.equal(
      determineCleanupStatus({
        inspectionSucceeded: true,
        ownershipVerified: true,
        cleanupAttempted: true,
        cleanupSucceeded: true,
        remainingResources: 1,
      }),
      'CLEANUP_FAILED',
    );
    assert.equal(
      determineCleanupStatus({
        inspectionSucceeded: false,
        ownershipVerified: false,
      }),
      'CLEANUP_NOT_VERIFIED',
    );
    assert.equal(
      determineCleanupStatus({
        inspectionSucceeded: true,
        ownershipVerified: true,
        uncertain: true,
      }),
      'CLEANUP_NOT_VERIFIED',
    );
    assert.equal(mayRemoveRunMetadata('CLEANUP_VERIFIED'), true);
    assert.equal(mayRemoveRunMetadata('CLEANUP_FAILED'), false);
    assert.equal(mayRemoveRunMetadata('CLEANUP_NOT_VERIFIED'), false);
  });
});

describe('B0 asynchronous child-process management', () => {
  it('captures a successful bounded child process', async () => {
    const result = await runChildProcess(
      process.execPath,
      ['-e', 'process.stdout.write("safe-child")'],
      { label: 'safe child test', timeoutMs: 5_000, printOutput: false },
    );
    assert.equal(result.status, 0);
    assert.equal(result.stdout, 'safe-child');
  });

  it('terminates a child at its operation timeout and reports its status', async () => {
    await assert.rejects(
      runChildProcess(process.execPath, ['-e', 'setTimeout(() => {}, 10000)'], {
        label: 'timeout child test',
        timeoutMs: 100,
        printOutput: false,
      }),
      (error) =>
        error instanceof RunnerProcessError &&
        error.operation === 'timeout child test' &&
        error.timedOut &&
        error.status === null &&
        error.terminationUncertain,
    );
  });

  it('propagates timeout and cancellation as recognizable runner exit codes', () => {
    assert.equal(
      runnerExitCode(
        new RunnerProcessError({
          operation: 'bounded child test',
          timedOut: true,
        }),
      ),
      124,
    );
    assert.equal(
      runnerExitCode(
        new RunnerProcessError({
          operation: 'bounded child test',
          cancelled: true,
          signal: 'SIGTERM',
        }),
      ),
      143,
    );
  });

  it('recognizes timeouts propagated from the integration container', () => {
    assert.equal(
      isEmbeddedRunnerTimeout(
        new RunnerProcessError({
          operation: 'Integration runner',
          status: 1,
          output: 'B0_RUNNER_TIMEOUT:PostgreSQL integration tests',
        }),
      ),
      true,
    );
    assert.equal(
      isEmbeddedRunnerTimeout(
        new RunnerProcessError({
          operation: 'Integration runner',
          status: 124,
        }),
      ),
      true,
    );
    assert.equal(
      isEmbeddedRunnerTimeout(
        new RunnerProcessError({
          operation: 'Integration runner',
          status: 1,
        }),
      ),
      false,
    );
    assert.equal(
      isEmbeddedRunnerTimeout(
        new RunnerProcessError({
          operation: 'Integration runner',
          status: 1,
          outputTruncated: true,
        }),
      ),
      true,
    );
  });

  it('cancels the active child on a termination request', async () => {
    const cancellation = new RunCancellation();
    const child = runChildProcess(
      process.execPath,
      ['-e', 'setTimeout(() => {}, 10000)'],
      {
        label: 'cancel child test',
        timeoutMs: 5_000,
        cancellation,
        printOutput: false,
      },
    );
    setTimeout(() => cancellation.request('SIGTERM'), 50);
    await assert.rejects(
      child,
      (error) =>
        error instanceof RunnerProcessError &&
        error.operation === 'cancel child test' &&
        error.cancelled &&
        error.signal === 'SIGTERM' &&
        error.terminationUncertain,
    );
  });

  it('does not start new ordinary work after cancellation', () => {
    const cancellation = new RunCancellation();
    cancellation.request('SIGINT');
    assert.throws(() => cancellation.assertActive(), RunnerProcessError);
  });
});
