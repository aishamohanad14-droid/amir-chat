export function createTestRunId(): string;
export function isValidRunId(value: unknown): value is string;
export function parseRunnerArgs(args: string[]): void;
export function assertHostEnvironment(environment?: NodeJS.ProcessEnv): void;
export function assertSafeProjectResources(
  project: string,
  resources: {
    containers: string[];
    volumes: string[];
    networks: string[];
  },
): void;
export function writeRunMetadata(
  directory: string,
  runId: string,
  createdAt?: Date,
): string;
export function persistRunState(
  runDirectory: string,
  state:
    | 'PREPARED'
    | 'COMPOSE_STARTING'
    | 'RESOURCES_POSSIBLE'
    | 'CLEANUP_VERIFIED'
    | 'CLEANUP_FAILED'
    | 'CLEANUP_NOT_VERIFIED',
  sequence: number,
): string;
export function createRunMetadata(
  runId: string,
  createdAt?: Date,
): {
  directory: string;
  metadataPath: string;
  stateSequence: number;
  runId: string;
};
export function determineCleanupStatus(input: {
  inspectionSucceeded: boolean;
  ownershipVerified: boolean;
  cleanupAttempted?: boolean;
  cleanupSucceeded?: boolean;
  remainingResources?: number;
  uncertain?: boolean;
}): 'CLEANUP_VERIFIED' | 'CLEANUP_FAILED' | 'CLEANUP_NOT_VERIFIED';
export function mayRemoveRunMetadata(cleanupStatus: string): boolean;
export function isEmbeddedRunnerTimeout(error: unknown): boolean;
export function runnerExitCode(error: unknown): number;
export class RunnerProcessError extends Error {
  operation: string;
  status: number | null;
  signal: NodeJS.Signals | null;
  timedOut: boolean;
  cancelled: boolean;
  terminationUncertain: boolean;
  childClosed: boolean;
  output: string;
  outputTruncated: boolean;
}
export class RunCancellation {
  signalName: NodeJS.Signals | null;
  cleanupStarted: boolean;
  cleanupInterrupted: boolean;
  request(signalName: NodeJS.Signals): void;
  beginCleanup(): void;
  assertActive(options?: { allowDuringCleanup?: boolean }): void;
}
export function runChildProcess(
  executable: string,
  args: string[],
  options: {
    cwd?: string;
    env?: NodeJS.ProcessEnv;
    secrets?: string[];
    label?: string;
    timeoutMs: number;
    cancellation?: RunCancellation;
    allowDuringCleanup?: boolean;
    printOutput?: boolean;
  },
): Promise<{
  status: number | null;
  signal: NodeJS.Signals | null;
  stdout: string;
  stderr: string;
  outputTruncated: boolean;
}>;
export function validateTestCounts(report: unknown): {
  total: number;
  passed: number;
  failed: number;
  skipped: number;
  totalSuites: number;
  files: string[];
};
export function readTestCounts(
  reportPath: string,
): ReturnType<typeof validateTestCounts>;
export function runVerifiedIntegrationSequence(
  verifyIdentity: () => Promise<void>,
  migrate: () => Promise<void>,
  runTests: () => Promise<void>,
): Promise<void>;
