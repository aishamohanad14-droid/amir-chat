import { randomBytes } from 'node:crypto';
import {
  chmodSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const apiDirectory = path.resolve(scriptDirectory, '..');
const repositoryDirectory = path.resolve(apiDirectory, '..', '..');
const composeFile = path.join(
  repositoryDirectory,
  'infrastructure',
  'docker',
  'compose.phase2-test.yaml',
);
const postgresImage =
  'postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f';
const runnerImage = 'amir-chat-b0-integration:ci';
const runnerImageLabel = 'org.amir-chat.b0.integration';
const runIdPattern = /^amir-b0-([a-f0-9]{32})$/;
const allowedServices = new Set(['postgres', 'integration']);
const taskIdentifier = 'B0_TASK_21B';
const expectedIntegrationFiles = [
  'test/integration/test-database.identity.integration-spec.ts',
];
const expectedIntegrationTestNames = [
  'isolated PostgreSQL identity uses the unique run database and restricted application role',
  'isolated PostgreSQL identity has no PUBLIC CONNECT grants and cannot connect outside this run',
];
const expectedIntegrationTestCount = 2;
const childTimeoutsMs = Object.freeze({
  dockerPreflight: 10_000,
  composePreflight: 10_000,
  imageInspection: 10_000,
  resourceInspection: 10_000,
  postgresStartup: 90_000,
  integrationRun: 360_000,
  identityQuery: 10_000,
  migration: 120_000,
  vitest: 180_000,
  cleanup: 30_000,
});
const childKillGraceMs = 1_500;
const childCloseGraceMs = 3_000;
const maxCapturedOutputBytes = 10 * 1024 * 1024;
const cleanupStatuses = new Set([
  'CLEANUP_VERIFIED',
  'CLEANUP_FAILED',
  'CLEANUP_NOT_VERIFIED',
]);

export class RunnerProcessError extends Error {
  constructor({
    operation,
    status = null,
    signal = null,
    timedOut = false,
    cancelled = false,
    terminationUncertain = false,
    childClosed = true,
    output = '',
    outputTruncated = false,
    cause,
  }) {
    const outcome = timedOut
      ? 'timed out'
      : cancelled
        ? 'was cancelled'
        : cause
          ? 'could not be executed'
          : `exited with code ${status ?? 'unknown'}`;
    super(
      `${operation} ${outcome} (status=${status ?? 'unknown'}, signal=${signal ?? 'none'})`,
    );
    this.name = 'RunnerProcessError';
    this.operation = operation;
    this.status = status;
    this.signal = signal;
    this.timedOut = timedOut;
    this.cancelled = cancelled;
    this.terminationUncertain = terminationUncertain;
    this.childClosed = childClosed;
    this.output = output;
    this.outputTruncated = outputTruncated;
    if (cause) this.cause = cause;
  }
}

export class RunCancellation {
  constructor() {
    this.signalName = null;
    this.cleanupStarted = false;
    this.cleanupInterrupted = false;
    this.activeCancellation = null;
  }

  request(signalName) {
    if (!this.signalName) {
      this.signalName = signalName;
      if (this.cleanupStarted) this.cleanupInterrupted = true;
      this.activeCancellation?.();
      return;
    }
    if (this.cleanupStarted) {
      this.cleanupInterrupted = true;
      this.activeCancellation?.();
    }
  }

  beginCleanup() {
    this.cleanupStarted = true;
  }

  assertActive({ allowDuringCleanup = false } = {}) {
    if (
      (!allowDuringCleanup && this.signalName) ||
      (allowDuringCleanup && this.cleanupInterrupted)
    ) {
      throw new RunnerProcessError({
        operation: 'Runner operation',
        cancelled: true,
        signal: this.cleanupInterrupted
          ? 'repeated termination signal'
          : this.signalName,
        terminationUncertain: true,
      });
    }
  }

  registerActiveCancellation(callback, { allowDuringCleanup = false } = {}) {
    this.activeCancellation = callback;
    try {
      this.assertActive({ allowDuringCleanup });
    } catch (error) {
      callback();
      throw error;
    }
    return () => {
      if (this.activeCancellation === callback) this.activeCancellation = null;
    };
  }
}

export function determineCleanupStatus({
  inspectionSucceeded,
  ownershipVerified,
  cleanupAttempted = false,
  cleanupSucceeded = false,
  remainingResources = 0,
  uncertain = false,
}) {
  if (uncertain || !inspectionSucceeded || !ownershipVerified) {
    return 'CLEANUP_NOT_VERIFIED';
  }
  if ((cleanupAttempted && !cleanupSucceeded) || remainingResources > 0) {
    return 'CLEANUP_FAILED';
  }
  return 'CLEANUP_VERIFIED';
}

export function mayRemoveRunMetadata(cleanupStatus) {
  return cleanupStatus === 'CLEANUP_VERIFIED';
}

export function isEmbeddedRunnerTimeout(error) {
  return (
    error instanceof RunnerProcessError &&
    error.operation === 'Integration runner' &&
    (error.status === 124 ||
      error.outputTruncated ||
      error.output.includes('B0_RUNNER_TIMEOUT:'))
  );
}

export function createTestRunId() {
  return `amir-b0-${randomBytes(16).toString('hex')}`;
}

export function isValidRunId(value) {
  return typeof value === 'string' && runIdPattern.test(value);
}

export function parseRunnerArgs(args) {
  if (args.length !== 0) {
    throw new Error(
      'Custom Compose project IDs and runner arguments are not accepted',
    );
  }
}

export async function runVerifiedIntegrationSequence(
  verifyIdentity,
  migrate,
  runTests,
) {
  await verifyIdentity();
  await migrate();
  await runTests();
}

function redactOutput(value, secrets = []) {
  let safe = String(value);
  for (const secret of secrets) {
    if (secret) safe = safe.split(secret).join('[REDACTED]');
  }
  return safe.replace(
    /postgres(?:ql)?:\/\/[^\s"'<>]+/gi,
    '[REDACTED_DATABASE_URL]',
  );
}

export function runChildProcess(executable, args, options = {}) {
  const operation = options.label ?? executable;
  const timeoutMs = options.timeoutMs;
  if (!Number.isInteger(timeoutMs) || timeoutMs < 1) {
    throw new TypeError(`${operation} requires a positive timeoutMs`);
  }
  options.cancellation?.assertActive({
    allowDuringCleanup: options.allowDuringCleanup,
  });

  return new Promise((resolve, reject) => {
    let child;
    try {
      child = spawn(executable, args, {
        cwd: options.cwd ?? repositoryDirectory,
        env: options.env ?? process.env,
        windowsHide: true,
        detached: process.platform !== 'win32',
        stdio: ['ignore', 'pipe', 'pipe'],
      });
    } catch (cause) {
      reject(new RunnerProcessError({ operation, cause }));
      return;
    }

    let stdoutChunks = [];
    let stderrChunks = [];
    let capturedBytes = 0;
    let outputExceededLimit = false;
    let timedOut = false;
    let cancelled = false;
    let childError;
    let terminationError;
    let closed = false;
    let settled = false;
    let terminateTimer;
    let closeTimer;

    const collect = (chunks, chunk) => {
      capturedBytes += chunk.length;
      if (capturedBytes > maxCapturedOutputBytes) {
        outputExceededLimit = true;
        stdoutChunks = [];
        stderrChunks = [];
        return;
      }
      if (!outputExceededLimit) chunks.push(chunk);
    };
    child.stdout.on('data', (chunk) => collect(stdoutChunks, chunk));
    child.stderr.on('data', (chunk) => collect(stderrChunks, chunk));

    const clearTimers = () => {
      clearTimeout(timeoutTimer);
      clearTimeout(terminateTimer);
      clearTimeout(closeTimer);
    };
    const finishError = (error) => {
      if (settled) return;
      settled = true;
      clearTimers();
      unregisterCancellation?.();
      reject(error);
    };
    const terminate = (reason) => {
      if (settled || timedOut || cancelled) return;
      timedOut = reason === 'timeout';
      cancelled = reason === 'cancelled';
      try {
        if (process.platform !== 'win32' && child.pid) {
          process.kill(-child.pid, 'SIGTERM');
        } else {
          child.kill('SIGTERM');
        }
      } catch (error) {
        terminationError = error;
        try {
          child.kill('SIGTERM');
        } catch (fallbackError) {
          terminationError = fallbackError;
        }
      }
      terminateTimer = setTimeout(() => {
        try {
          if (process.platform !== 'win32' && child.pid) {
            process.kill(-child.pid, 'SIGKILL');
          } else {
            child.kill('SIGKILL');
          }
        } catch (error) {
          terminationError = error;
          try {
            child.kill('SIGKILL');
          } catch (fallbackError) {
            terminationError = fallbackError;
          }
        }
      }, childKillGraceMs);
      closeTimer = setTimeout(() => {
        if (closed) return;
        child.stdout.destroy();
        child.stderr.destroy();
        child.unref();
        finishError(
          new RunnerProcessError({
            operation,
            timedOut,
            cancelled,
            signal: cancelled ? options.cancellation?.signalName : null,
            terminationUncertain: true,
            childClosed: false,
            cause: terminationError,
          }),
        );
      }, childKillGraceMs + childCloseGraceMs);
    };
    const unregisterCancellation =
      options.cancellation?.registerActiveCancellation(
        () => terminate('cancelled'),
        { allowDuringCleanup: options.allowDuringCleanup },
      );
    const timeoutTimer = setTimeout(() => terminate('timeout'), timeoutMs);

    child.once('error', (error) => {
      childError = error;
    });
    child.once('close', (status, signal) => {
      closed = true;
      if (settled) return;
      const stdout = outputExceededLimit
        ? ''
        : Buffer.concat(stdoutChunks).toString('utf8');
      const stderr = outputExceededLimit
        ? ''
        : Buffer.concat(stderrChunks).toString('utf8');
      const output = outputExceededLimit
        ? '[child output omitted: capture limit exceeded]\n'
        : redactOutput(stdout + stderr, options.secrets ?? []);
      if (options.printOutput !== false && output.trim()) {
        process.stdout.write(output);
      }
      if (childError || timedOut || cancelled) {
        finishError(
          new RunnerProcessError({
            operation,
            status,
            signal,
            timedOut,
            cancelled,
            terminationUncertain: timedOut || cancelled,
            cause: childError ?? terminationError,
          }),
        );
        return;
      }
      settled = true;
      clearTimers();
      unregisterCancellation?.();
      resolve({
        status,
        signal,
        outputTruncated: outputExceededLimit,
        stdout: redactOutput(stdout, options.secrets ?? []),
        stderr: redactOutput(stderr, options.secrets ?? []),
      });
    });
  });
}

async function runCommand(executable, args, options = {}) {
  const operation = options.label ?? executable;
  const result = await runChildProcess(executable, args, options);
  if (result.status !== 0) {
    throw new RunnerProcessError({
      operation,
      status: result.status,
      signal: result.signal,
      output: `${result.stdout}${result.stderr}`,
      outputTruncated: result.outputTruncated,
    });
  }
  return redactOutput(result.stdout, options.secrets ?? []).trim();
}

async function runCommandStatus(executable, args, options = {}) {
  return runChildProcess(executable, args, {
    ...options,
    printOutput: false,
  });
}

export function assertHostEnvironment(environment = process.env) {
  if (environment.NODE_ENV !== 'test') {
    throw new Error('Isolated integration runs require NODE_ENV=test exactly');
  }
  for (const name of [
    'B0_RUN_ID',
    'TEST_DATABASE_NAME',
    'B0_BOOTSTRAP_PASSWORD',
    'B0_TEST_APP_PASSWORD',
  ]) {
    if (environment[name] !== undefined) {
      throw new Error(`${name} must not be inherited by the host runner`);
    }
  }
  for (const name of [
    'DATABASE_URL',
    'REDIS_URL',
    'TEST_DATABASE_URL',
    'TEST_REDIS_URL',
  ]) {
    if (environment[name] !== undefined) {
      throw new Error(`${name} must not be inherited by the host runner`);
    }
  }
  if (environment.B0_INTEGRATION_CONTAINER !== undefined) {
    throw new Error('B0_INTEGRATION_CONTAINER is reserved for Compose');
  }
}

function dockerEnvironment() {
  return {
    ...process.env,
    COMPOSE_DISABLE_ENV_FILE: '1',
  };
}

function composeArguments(envFile, project, args) {
  return [
    'compose',
    '--env-file',
    envFile,
    '-f',
    composeFile,
    '--project-name',
    project,
    ...args,
  ];
}

export function writeRunMetadata(directory, runId, createdAt = new Date()) {
  if (!isValidRunId(runId) || Number.isNaN(createdAt.getTime())) {
    throw new TypeError('Run metadata requires a valid run ID and timestamp');
  }
  const metadataPath = path.join(directory, 'run-metadata.json');
  const metadata = {
    taskId: taskIdentifier,
    runId,
    projectName: runId,
    createdAt: createdAt.toISOString(),
  };
  writeFileSync(metadataPath, `${JSON.stringify(metadata, null, 2)}\n`, {
    encoding: 'utf8',
    mode: 0o600,
    flag: 'wx',
  });
  if (process.platform !== 'win32') chmodSync(metadataPath, 0o600);
  return metadataPath;
}

export function persistRunState(runDirectory, state, sequence) {
  if (
    !cleanupStatuses.has(state) &&
    !['PREPARED', 'COMPOSE_STARTING', 'RESOURCES_POSSIBLE'].includes(state)
  ) {
    throw new TypeError(`Unsupported runner state: ${state}`);
  }
  const file = path.join(
    runDirectory,
    `state-${String(sequence).padStart(3, '0')}-${state}.json`,
  );
  writeFileSync(
    file,
    `${JSON.stringify({ state, updatedAt: new Date().toISOString() }, null, 2)}\n`,
    { encoding: 'utf8', mode: 0o600, flag: 'wx' },
  );
  if (process.platform !== 'win32') chmodSync(file, 0o600);
  return file;
}

export function createRunMetadata(runId, createdAt = new Date()) {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'amir-b0-'));
  try {
    const metadataPath = writeRunMetadata(directory, runId, createdAt);
    persistRunState(directory, 'PREPARED', 1);
    return {
      directory,
      metadataPath,
      stateSequence: 1,
      runId,
    };
  } catch (error) {
    rmSync(directory, { recursive: true, force: true });
    throw error;
  }
}

function updateRunState(runMetadata, state) {
  runMetadata.stateSequence += 1;
  return persistRunState(
    runMetadata.directory,
    state,
    runMetadata.stateSequence,
  );
}

function createTemporaryEnvironmentFile(directory, runId, databaseName) {
  try {
    const bootstrapPassword = randomBytes(32).toString('base64url');
    const testPassword = randomBytes(32).toString('base64url');
    const file = path.join(directory, 'compose.env');
    const content = [
      `B0_RUN_ID=${runId}`,
      `TEST_DATABASE_NAME=${databaseName}`,
      `B0_BOOTSTRAP_PASSWORD=${bootstrapPassword}`,
      `B0_TEST_APP_PASSWORD=${testPassword}`,
      '',
    ].join('\n');
    writeFileSync(file, content, {
      encoding: 'utf8',
      mode: 0o600,
      flag: 'wx',
    });
    try {
      chmodSync(file, 0o600);
    } catch {
      if (process.platform !== 'win32')
        throw new Error('Temporary file permissions could not be restricted');
    }
    return {
      directory,
      file,
      secrets: [bootstrapPassword, testPassword],
    };
  } catch {
    throw new Error('Could not securely prepare temporary test configuration');
  }
}

async function inspectProjectResources(project, cancellation, options = {}) {
  const filter = `label=com.docker.compose.project=${project}`;
  const commandOptions = {
    timeoutMs: childTimeoutsMs.resourceInspection,
    cancellation,
    allowDuringCleanup: options.allowDuringCleanup,
    printOutput: false,
  };
  const containers = await runCommand(
    'docker',
    [
      'ps',
      '--all',
      '--filter',
      filter,
      '--format',
      '{{.ID}}|{{.Label "com.docker.compose.service"}}',
    ],
    { ...commandOptions, label: 'Inspect run containers' },
  );
  const volumes = await runCommand(
    'docker',
    ['volume', 'ls', '--filter', filter, '--format', '{{.Name}}'],
    { ...commandOptions, label: 'Inspect run volumes' },
  );
  const networks = await runCommand(
    'docker',
    ['network', 'ls', '--filter', filter, '--format', '{{.Name}}'],
    { ...commandOptions, label: 'Inspect run networks' },
  );
  return {
    containers: containers ? containers.split(/\r?\n/) : [],
    volumes: volumes ? volumes.split(/\r?\n/) : [],
    networks: networks ? networks.split(/\r?\n/) : [],
  };
}

export function assertSafeProjectResources(project, resources) {
  for (const container of resources.containers) {
    const [, service] = container.split('|');
    if (!service || !allowedServices.has(service)) {
      throw new Error(
        `Refusing cleanup of unexpected container in Compose project ${project}`,
      );
    }
  }
  if (
    resources.volumes.some((name) => name !== `${project}_pgdata`) ||
    resources.volumes.length > 1
  ) {
    throw new Error(
      `Refusing cleanup of unexpected volume in Compose project ${project}`,
    );
  }
  if (
    resources.networks.some((name) => name !== `${project}_test_internal`) ||
    resources.networks.length > 1
  ) {
    throw new Error(
      `Refusing cleanup of unexpected network in Compose project ${project}`,
    );
  }
}

async function requireImage(image, cancellation) {
  const result = await runCommandStatus('docker', ['image', 'inspect', image], {
    timeoutMs: childTimeoutsMs.imageInspection,
    cancellation,
    printOutput: false,
    label: `Inspect image ${image}`,
  });
  if (result.status !== 0) {
    throw new Error(
      `Required local image is unavailable: ${image}. No image was pulled.`,
    );
  }
}

async function requireApprovedRunnerImage(cancellation) {
  const label = await runCommand(
    'docker',
    [
      'image',
      'inspect',
      '--format',
      `{{ index .Config.Labels "${runnerImageLabel}" }}`,
      runnerImage,
    ],
    {
      printOutput: false,
      timeoutMs: childTimeoutsMs.imageInspection,
      cancellation,
      label: 'Inspect approved runner image label',
    },
  );
  if (label !== 'approved') {
    throw new Error('Integration runner image is not the approved B0 image');
  }
}

function listResourceIdentities(resources) {
  return [
    ...resources.containers.map((value) => `container ${value}`),
    ...resources.volumes.map((value) => `volume ${value}`),
    ...resources.networks.map((value) => `network ${value}`),
  ];
}

function resourceCount(resources) {
  return (
    resources.containers.length +
    resources.volumes.length +
    resources.networks.length
  );
}

function isUncertainProcessError(error) {
  return (
    error instanceof RunnerProcessError &&
    (error.timedOut || error.cancelled || error.terminationUncertain)
  );
}

export function runnerExitCode(error) {
  if (error instanceof RunnerProcessError && error.timedOut) return 124;
  if (error instanceof RunnerProcessError && error.cancelled) {
    return error.signal === 'SIGINT' ? 130 : 143;
  }
  return 1;
}

async function cleanupRunResources({
  project,
  projectMayExist,
  baselineVerified,
  initialResources,
  activeChildUncertain,
  cleanupUncertain,
  temporary,
  environment,
  cancellation,
}) {
  cancellation.beginCleanup();
  if (!projectMayExist) {
    return {
      status: determineCleanupStatus({
        inspectionSucceeded: baselineVerified,
        ownershipVerified:
          baselineVerified && resourceCount(initialResources) === 0,
        uncertain:
          activeChildUncertain ||
          cleanupUncertain ||
          cancellation.cleanupInterrupted,
      }),
    };
  }
  if (activeChildUncertain) {
    return { status: 'CLEANUP_NOT_VERIFIED' };
  }

  let inspectionSucceeded = false;
  let ownershipVerified = false;
  let cleanupAttempted = false;
  let cleanupSucceeded = false;
  let remainingResources = 0;
  let remainingIdentities = [];
  let uncertain = cleanupUncertain || cancellation.cleanupInterrupted;
  let cleanupError;

  try {
    const resources = await inspectProjectResources(project, cancellation, {
      allowDuringCleanup: true,
    });
    inspectionSucceeded = true;
    assertSafeProjectResources(project, resources);
    ownershipVerified = true;
    if (resourceCount(resources) > 0) {
      cleanupAttempted = true;
      await runCommand(
        'docker',
        composeArguments(temporary.file, project, [
          'down',
          '--volumes',
          '--timeout',
          '10',
        ]),
        {
          env: environment,
          secrets: temporary.secrets,
          timeoutMs: childTimeoutsMs.cleanup,
          cancellation,
          allowDuringCleanup: true,
          label: `Exact-project cleanup (${project})`,
        },
      );
      cleanupSucceeded = true;
    }

    inspectionSucceeded = false;
    if (cancellation.cleanupInterrupted) {
      uncertain = true;
    }
    const remaining = await inspectProjectResources(project, cancellation, {
      allowDuringCleanup: true,
    });
    inspectionSucceeded = true;
    remainingResources = resourceCount(remaining);
    remainingIdentities = listResourceIdentities(remaining);
  } catch (error) {
    cleanupError = error;
    uncertain =
      isUncertainProcessError(error) || cancellation.cleanupInterrupted;
    if (cleanupAttempted && error instanceof RunnerProcessError && !uncertain) {
      cleanupSucceeded = false;
    }
    if (!ownershipVerified) {
      inspectionSucceeded = false;
    }
  }

  const status = determineCleanupStatus({
    inspectionSucceeded,
    ownershipVerified,
    cleanupAttempted,
    cleanupSucceeded,
    remainingResources,
    uncertain,
  });
  if (status === 'CLEANUP_FAILED' && remainingResources > 0) {
    cleanupError = new Error(
      `Cleanup left resources in ${project}: ${remainingIdentities.join(', ')}`,
    );
  }
  return { status, error: cleanupError };
}

async function runHost(cancellation) {
  parseRunnerArgs(process.argv.slice(2));
  assertHostEnvironment();

  const runId = createTestRunId();
  if (!isValidRunId(runId)) {
    throw new Error('Generated Compose project identity failed validation');
  }
  const suffix = runIdPattern.exec(runId)[1];
  const databaseName = `b0_${suffix}`;
  const project = runId;
  let runMetadata;
  try {
    runMetadata = createRunMetadata(runId);
  } catch (error) {
    process.stdout.write(`B0 run ID: ${runId}\n`);
    process.stdout.write('B0 cleanup status: CLEANUP_NOT_VERIFIED\n');
    throw error;
  }
  process.stdout.write(
    `B0 run ID: ${runId}\nRun metadata: ${runMetadata.metadataPath}\n`,
  );
  let temporary;
  const environment = dockerEnvironment();
  let projectMayExist = false;
  let baselineVerified = false;
  let initialResources;
  let activeChildUncertain = false;
  let cleanupUncertain = false;
  let failure;

  try {
    temporary = createTemporaryEnvironmentFile(
      runMetadata.directory,
      runId,
      databaseName,
    );
    await runCommand('docker', ['version', '--format', '{{.Server.Version}}'], {
      env: environment,
      printOutput: false,
      timeoutMs: childTimeoutsMs.dockerPreflight,
      cancellation,
      label: 'Docker daemon preflight',
    });
    await runCommand('docker', ['compose', 'version', '--short'], {
      env: environment,
      printOutput: false,
      timeoutMs: childTimeoutsMs.composePreflight,
      cancellation,
      label: 'Docker Compose preflight',
    });
    initialResources = await inspectProjectResources(project, cancellation);
    if (resourceCount(initialResources) > 0) {
      throw new Error(
        `Generated project identity already exists; refusing reuse: ${project}`,
      );
    }
    baselineVerified = true;
    await requireImage(postgresImage, cancellation);
    await requireApprovedRunnerImage(cancellation);

    const compose = (args, label, timeoutMs) =>
      runCommand('docker', composeArguments(temporary.file, project, args), {
        env: environment,
        secrets: temporary.secrets,
        timeoutMs,
        cancellation,
        label,
      });

    updateRunState(runMetadata, 'COMPOSE_STARTING');
    projectMayExist = true;
    await compose(
      [
        'up',
        '--detach',
        '--wait',
        '--wait-timeout',
        '60',
        '--pull',
        'never',
        'postgres',
      ],
      'Disposable PostgreSQL startup',
      childTimeoutsMs.postgresStartup,
    );
    updateRunState(runMetadata, 'RESOURCES_POSSIBLE');
    assertSafeProjectResources(
      project,
      await inspectProjectResources(project, cancellation),
    );

    await compose(
      ['run', '--rm', '--no-deps', 'integration'],
      'Integration runner',
      childTimeoutsMs.integrationRun,
    );
    cancellation.assertActive();
  } catch (error) {
    failure = error;
    const embeddedTimeout = isEmbeddedRunnerTimeout(error);
    cleanupUncertain = isUncertainProcessError(error) || embeddedTimeout;
    activeChildUncertain =
      error instanceof RunnerProcessError &&
      error.terminationUncertain &&
      !error.childClosed;
  } finally {
    try {
      const cleanup = await cleanupRunResources({
        project,
        projectMayExist,
        baselineVerified,
        initialResources,
        activeChildUncertain,
        cleanupUncertain,
        temporary,
        environment,
        cancellation,
      });
      let cleanupStatus = cleanup.status;
      try {
        updateRunState(runMetadata, cleanupStatus);
      } catch (error) {
        cleanupStatus = 'CLEANUP_NOT_VERIFIED';
        cleanup.error = error;
      }
      if (mayRemoveRunMetadata(cleanupStatus)) {
        try {
          rmSync(runMetadata.directory, { recursive: true, force: true });
        } catch (error) {
          cleanupStatus = 'CLEANUP_FAILED';
          try {
            updateRunState(runMetadata, cleanupStatus);
          } catch {
            cleanupStatus = 'CLEANUP_NOT_VERIFIED';
          }
          cleanup.error = error;
        }
      }
      process.stdout.write(`B0 cleanup status: ${cleanupStatus}\n`);
      if (cleanupStatus !== 'CLEANUP_VERIFIED') {
        process.stdout.write(
          `B0 run metadata retained: ${runMetadata.directory}\n`,
        );
      }
      if (cleanupStatus !== 'CLEANUP_VERIFIED') {
        failure = new Error(
          `${failure ? `${failure.message}; ` : ''}${cleanupStatus}${cleanup.error ? `: ${cleanup.error.message}` : ''}; run metadata retained`,
        );
      }
    } catch (error) {
      process.stdout.write('B0 cleanup status: CLEANUP_NOT_VERIFIED\n');
      process.stdout.write(
        `B0 run metadata retained: ${runMetadata.directory}\n`,
      );
      failure = new Error(
        `${failure ? `${failure.message}; ` : ''}CLEANUP_NOT_VERIFIED: ${error instanceof Error ? error.message : 'unknown cleanup error'}; run metadata retained`,
      );
    }
  }

  if (failure) {
    throw failure;
  }
  process.stdout.write(`Isolated integration run passed: ${project}\n`);
}

function validateContainerEnvironment() {
  if (process.env.NODE_ENV !== 'test') {
    throw new Error('Integration container requires NODE_ENV=test exactly');
  }
  for (const name of ['DATABASE_URL', 'REDIS_URL', 'TEST_REDIS_URL']) {
    if (process.env[name] !== undefined) {
      throw new Error(`${name} is forbidden in the integration container`);
    }
  }

  const runId = process.env.TEST_RUN_ID;
  if (!isValidRunId(runId)) {
    throw new Error('TEST_RUN_ID is invalid');
  }
  const suffix = runIdPattern.exec(runId)[1];
  const databaseName = `b0_${suffix}`;
  if (process.env.TEST_DATABASE_NAME !== databaseName) {
    throw new Error('TEST_DATABASE_NAME does not match TEST_RUN_ID');
  }

  const rawUrl = process.env.TEST_DATABASE_URL;
  let parsed;
  try {
    parsed = new URL(rawUrl);
  } catch {
    throw new Error('TEST_DATABASE_URL is invalid');
  }
  if (
    !['postgres:', 'postgresql:'].includes(parsed.protocol) ||
    parsed.hostname !== 'postgres' ||
    parsed.port !== '5432' ||
    parsed.username !== 'b0_test_app' ||
    !parsed.password ||
    parsed.pathname !== `/${databaseName}` ||
    parsed.search ||
    parsed.hash
  ) {
    throw new Error(
      'TEST_DATABASE_URL does not match the approved isolated target',
    );
  }
  return { runId, databaseName, databaseUrl: rawUrl };
}

async function verifyConnectedDatabase(identity) {
  const { Client } = await import('pg');
  const client = new Client({
    connectionString: identity.databaseUrl,
    connectionTimeoutMillis: 5000,
    query_timeout: childTimeoutsMs.identityQuery,
  });
  try {
    await client.connect();
  } catch (error) {
    if (error?.code === 'ETIMEDOUT') {
      throw new RunnerProcessError({
        operation: 'PostgreSQL identity connection',
        timedOut: true,
        terminationUncertain: true,
        cause: error,
      });
    }
    throw error;
  }
  try {
    let result;
    try {
      result = await client.query(`
      SELECT
        current_database() AS database_name,
        current_user AS user_name,
        session_user AS session_user,
        (
          SELECT pg_get_userbyid(database.datdba)
          FROM pg_database AS database
          WHERE database.datname = current_database()
        ) AS database_owner,
        has_database_privilege(
          current_user,
          current_database(),
          'CONNECT'
        ) AS can_connect_database,
        pg_has_role(current_user, 'b0_bootstrap', 'MEMBER') AS is_bootstrap_member,
        role.rolsuper AS is_superuser,
        role.rolcreatedb AS can_create_database,
        role.rolcreaterole AS can_create_role,
        role.rolreplication AS can_replicate,
        role.rolbypassrls AS can_bypass_rls,
        COALESCE(
          (
            SELECT json_agg(
              json_build_object(
                'name', database.datname,
                'canConnect', has_database_privilege(
                  current_user,
                  database.datname,
                  'CONNECT'
                ),
                'publicCanConnect', EXISTS (
                  SELECT 1
                  FROM aclexplode(
                    COALESCE(
                      database.datacl,
                      acldefault('d', database.datdba)
                    )
                  ) AS acl
                  WHERE acl.grantee = 0
                    AND acl.privilege_type = 'CONNECT'
                )
              )
            )
            FROM pg_database AS database
            WHERE database.datallowconn
          ),
          '[]'::json
        ) AS databases
      FROM pg_roles AS role
      WHERE role.rolname = current_user
    `);
    } catch (error) {
      if (error?.message === 'Query read timeout') {
        throw new RunnerProcessError({
          operation: 'PostgreSQL identity query',
          timedOut: true,
          terminationUncertain: true,
          cause: error,
        });
      }
      throw error;
    }
    const row = result.rows[0];
    if (
      !row ||
      row.database_name !== identity.databaseName ||
      row.user_name !== 'b0_test_app' ||
      row.session_user !== 'b0_test_app' ||
      row.database_owner !== 'b0_bootstrap' ||
      !row.can_connect_database ||
      row.is_bootstrap_member ||
      row.is_superuser ||
      row.can_create_database ||
      row.can_create_role ||
      row.can_replicate ||
      row.can_bypass_rls ||
      row.databases.some(
        (database) =>
          database.publicCanConnect ||
          (database.name !== identity.databaseName && database.canConnect),
      )
    ) {
      throw new Error(
        'Connected PostgreSQL identity or role privileges are not approved',
      );
    }
  } finally {
    await client.end();
  }
}

function normalizeIntegrationFile(filename) {
  if (typeof filename !== 'string' || filename.trim() === '') return null;
  const normalized = filename.replace(/\\/g, '/').replace(/^\.\//, '');
  const marker = '/test/integration/';
  const markerIndex = normalized.lastIndexOf(marker);
  const relative =
    markerIndex >= 0 ? normalized.slice(markerIndex + 1) : normalized;
  return path.posix.normalize(relative);
}

export function validateTestCounts(report) {
  if (!report || typeof report !== 'object' || Array.isArray(report)) {
    throw new Error('Integration test report must be a JSON object');
  }
  const total = report.numTotalTests;
  const passed = report.numPassedTests;
  const failed = report.numFailedTests;
  const pending = report.numPendingTests;
  const todo = report.numTodoTests;
  const skipped = (pending ?? 0) + (todo ?? 0);
  if (
    Number.isInteger(total) &&
    Number.isInteger(passed) &&
    Number.isInteger(failed) &&
    (total === 0 ||
      passed !== total ||
      failed !== 0 ||
      skipped !== 0)
  ) {
    throw new Error(
      'Integration tests must all execute and pass',
    );
  }
  if (!Array.isArray(report.testResults)) {
    if (
      Number.isInteger(total) &&
      Number.isInteger(passed) &&
      Number.isInteger(failed) &&
      total > 0 &&
      passed === total &&
      failed === 0 &&
      skipped === 0
    ) {
      return { total, passed, failed, skipped };
    }
    throw new Error('Integration test report is missing testResults');
  }

  const actualFiles = report.testResults.map((result) =>
    normalizeIntegrationFile(result?.name),
  );
  if (
    actualFiles.some((file) => !file) ||
    actualFiles.length !== expectedIntegrationFiles.length ||
    [...actualFiles].sort().join('\n') !==
      [...expectedIntegrationFiles].sort().join('\n')
  ) {
    throw new Error(
      `Integration test files must exactly match: ${expectedIntegrationFiles.join(', ')}`,
    );
  }

  const assertions = report.testResults.flatMap((result) =>
    Array.isArray(result?.assertionResults) ? result.assertionResults : [],
  );
  const actualTestNames = assertions.map((test) => test?.fullName);
  const totalSuites = report.numTotalTestSuites;
  const passedSuites = report.numPassedTestSuites;
  const failedSuites = report.numFailedTestSuites;
  const pendingSuites = report.numPendingTestSuites;
  if (
    !Number.isInteger(total) ||
    !Number.isInteger(passed) ||
    !Number.isInteger(failed) ||
    !Number.isInteger(pending) ||
    !Number.isInteger(todo) ||
    !Number.isInteger(skipped) ||
    totalSuites !== expectedIntegrationFiles.length ||
    passedSuites !== expectedIntegrationFiles.length ||
    failedSuites !== 0 ||
    pendingSuites !== 0 ||
    report.success !== true ||
    report.testResults.some((result) => result?.status !== 'passed') ||
    total !== expectedIntegrationTestCount ||
    assertions.length !== expectedIntegrationTestCount ||
    actualTestNames.some((name) => typeof name !== 'string') ||
    [...actualTestNames].sort().join('\n') !==
      [...expectedIntegrationTestNames].sort().join('\n') ||
    assertions.some((test) => test?.status !== 'passed') ||
    passed !== expectedIntegrationTestCount ||
    failed !== 0 ||
    skipped !== 0
  ) {
    throw new Error(
      `Integration test report must contain exactly ${expectedIntegrationTestCount} passing tests (total=${total}, passed=${passed}, failed=${failed}, skipped=${skipped})`,
    );
  }
  return {
    total,
    passed,
    failed,
    skipped,
    totalSuites,
    files: actualFiles,
  };
}

export function readTestCounts(reportPath) {
  let contents;
  try {
    contents = readFileSync(reportPath, 'utf8');
  } catch {
    throw new Error('Integration test JSON report is missing or unreadable');
  }
  let report;
  try {
    report = JSON.parse(contents);
  } catch {
    throw new Error('Integration test JSON report is malformed');
  }
  return validateTestCounts(report);
}

async function runInContainer(cancellation) {
  const identity = validateContainerEnvironment();
  const reportDirectory = mkdtempSync(
    path.join(os.tmpdir(), 'amir-b0-report-'),
  );
  const reportPath = path.join(reportDirectory, 'vitest.json');
  const secrets = [
    identity.databaseUrl,
    new URL(identity.databaseUrl).password,
  ];
  const childEnvironment = { ...process.env };

  try {
    cancellation.assertActive();
    await runVerifiedIntegrationSequence(
      () => verifyConnectedDatabase(identity),
      async () => {
        await runCommand('pnpm', ['exec', 'prisma', 'migrate', 'deploy'], {
          cwd: apiDirectory,
          env: childEnvironment,
          secrets,
          timeoutMs: childTimeoutsMs.migration,
          cancellation,
          label: 'Disposable test database migrations',
        });
      },
      async () => {
        await runCommand(
          'pnpm',
          [
            'exec',
            'vitest',
            'run',
            '--config',
            './vitest.config.integration.ts',
            '--reporter=json',
            `--outputFile=${reportPath}`,
          ],
          {
            cwd: apiDirectory,
            env: childEnvironment,
            secrets,
            timeoutMs: childTimeoutsMs.vitest,
            cancellation,
            label: 'PostgreSQL integration tests',
          },
        );
        const counts = readTestCounts(reportPath);
        process.stdout.write(
          `Integration tests: ${counts.passed}/${counts.total} passed; ${counts.skipped} skipped\n`,
        );
      },
    );
  } finally {
    rmSync(reportDirectory, { recursive: true, force: true });
  }
}

const invokedPath = process.argv[1]
  ? pathToFileURL(path.resolve(process.argv[1])).href
  : '';
if (invokedPath === import.meta.url) {
  const cancellation = new RunCancellation();
  const onInterrupt = () => cancellation.request('SIGINT');
  const onTerminate = () => cancellation.request('SIGTERM');
  process.on('SIGINT', onInterrupt);
  process.on('SIGTERM', onTerminate);
  try {
    if (process.env.B0_INTEGRATION_CONTAINER === '1') {
      if (process.argv.length !== 2) {
        throw new Error('Integration container accepts no custom arguments');
      }
      await runInContainer(cancellation);
    } else {
      await runHost(cancellation);
    }
  } catch (error) {
    if (error instanceof RunnerProcessError && error.timedOut) {
      process.stderr.write(`B0_RUNNER_TIMEOUT:${error.operation}\n`);
    }
    process.stderr.write(
      `${error instanceof Error ? error.message : 'Isolated integration run failed'}\n`,
    );
    process.exitCode = runnerExitCode(error);
  } finally {
    process.off('SIGINT', onInterrupt);
    process.off('SIGTERM', onTerminate);
  }
}
