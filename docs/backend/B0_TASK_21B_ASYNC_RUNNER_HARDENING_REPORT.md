# B0 Task 21B — Async Runner Hardening Report

**Task date:** 2026-12-08  
**Scope:** Source-only hardening of the B0 isolated PostgreSQL runner, its declaration, and focused local tests.

## Status

**PASS WITH LIMITATIONS**

Implementation and local validation are complete. Docker, PostgreSQL, Redis, migrations, and integration tests were not run, as required by the authorization. Consequently, behavior that depends on the real Docker Compose/runtime boundary remains unverified.

## Implementation

`apps/api/scripts/run-isolated-tests.mjs` now uses asynchronous `spawn` orchestration rather than synchronous child-process calls. Each operation has a deadline; the runner captures bounded output, redacts known credentials and database URLs, handles `SIGINT`/`SIGTERM`, and does not start ordinary work after cancellation.

Timeouts inside the integration container are reported with a non-secret `B0_RUNNER_TIMEOUT` marker and exit code `124`. The host treats that marker, exit code, or truncated integration-run output as uncertain and will not report cleanup as verified. This is conservative if the output limit is exceeded for a non-timeout failure.

The runner enforces exactly one integration file and exactly two passing cases:

- `test/integration/test-database.identity.integration-spec.ts`
- `isolated PostgreSQL identity uses the unique run database and restricted application role`
- `isolated PostgreSQL identity has no PUBLIC CONNECT grants and cannot connect outside this run`

The JSON report must contain the expected file and exact case names, consistent suite/test counters, and passing statuses. Missing, malformed, unexpected, duplicate, skipped, pending, todo, or inconsistent results fail the run.

## Timeouts and cancellation

| Operation                      |           Limit |
| ------------------------------ | --------------: |
| Docker and Compose preflight   | 10 seconds each |
| Image and resource inspection  | 10 seconds each |
| PostgreSQL startup             |      90 seconds |
| Integration Compose run        |     360 seconds |
| PostgreSQL identity connection |       5 seconds |
| PostgreSQL identity query      |      10 seconds |
| Migrations                     |     120 seconds |
| Vitest                         |     180 seconds |
| Exact-project cleanup          |      30 seconds |

Compose startup also has its existing 60-second `--wait-timeout`. A timed-out process receives `SIGTERM`; after 1.5 seconds the runner attempts `SIGKILL`, then waits up to a further 3 seconds for process closure. If closure cannot be confirmed, the child is treated as uncertain. The PostgreSQL driver’s `Query read timeout` and connection `ETIMEDOUT` are also propagated as timeouts.

The runner handles the first `SIGINT`/`SIGTERM` by cancelling its active child and attempting exact-project cleanup when safe. A repeated signal during cleanup interrupts that attempt and makes cleanup unverified. On POSIX, termination targets the child process group; on Windows, it targets the direct child only. A timeout, uncertain child termination, or uncatchable process termination may leave descendants or resources whose state cannot be proved; the runner retains its metadata and temporary configuration in those cases.

## Metadata and cleanup state

Before preflight or child execution, the host generates a unique run ID and writes non-secret metadata containing only the task ID, run ID, Compose project name, and creation time. Lifecycle states are appended as separate files. Generated temporary Compose credentials are kept in the same run directory and are not written to metadata or emitted in logs.

The runner reports exactly one of:

- `CLEANUP_VERIFIED`: ownership was checked, cleanup (if needed) completed, and follow-up inspection found no run resources.
- `CLEANUP_FAILED`: cleanup failed or run-owned resources remain.
- `CLEANUP_NOT_VERIFIED`: inspection, process termination, cancellation, or cleanup state is uncertain.

Metadata and temporary configuration are removed only after `CLEANUP_VERIFIED`. In all other states they are retained for diagnosis. POSIX files are restricted to mode `0600`; Windows uses the platform’s inherited ACLs, which were not independently inspected.

## Validation

All commands below completed with exit code **0**:

| Command                                                                                                                                                                                                                                      | Result                                   |
| -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- |
| `node --check apps\api\scripts\run-isolated-tests.mjs`                                                                                                                                                                                       | Passed                                   |
| `node --check apps\api\scripts\run-isolated-tests.spec.mjs`                                                                                                                                                                                  | Passed                                   |
| `node --test apps\api\scripts\run-isolated-tests.spec.mjs`                                                                                                                                                                                   | 17 passed; 0 failed, skipped, or pending |
| `pnpm exec oxlint scripts\run-isolated-tests.mjs scripts\run-isolated-tests.d.mts scripts\run-isolated-tests.spec.mjs` (from `apps\api`)                                                                                                     | Passed                                   |
| `pnpm exec tsc --noEmit --incremental false --pretty false` (from `apps\api`)                                                                                                                                                                | Passed                                   |
| `pnpm exec prettier --check apps\api\scripts\run-isolated-tests.mjs apps\api\scripts\run-isolated-tests.d.mts apps\api\scripts\run-isolated-tests.spec.mjs docs\backend\B0_TASK_21B_ASYNC_RUNNER_HARDENING_REPORT.md` (from repository root) | Passed                                   |

The focused unit tests use only temporary local files and harmless Node child processes. They cover report inventory/count validation, metadata and cleanup-state decisions, process timeout and cancellation, and propagation of container timeouts. They do not invoke Docker or application services.

## Changed files

- `apps/api/scripts/run-isolated-tests.mjs`
- `apps/api/scripts/run-isolated-tests.d.mts`
- `apps/api/scripts/run-isolated-tests.spec.mjs`
- `docs/backend/B0_TASK_21B_ASYNC_RUNNER_HARDENING_REPORT.md`

## Remaining limitations

- Docker Compose exit-code and timeout-marker propagation, actual resource inspection/cleanup, PostgreSQL connection/query timeout behavior, migrations, and the integration suite were not exercised.
- No build or image operation was performed, so the required local runner image and its approval label remain unverified.
- Windows descendant-process termination and inherited file ACL behavior require platform-specific runtime verification.
- A `SIGKILL`, machine shutdown, or equivalent uncatchable termination cannot run cleanup; the early metadata is intended to preserve the run identity for later reconciliation.

**EXECUTION STATUS: SOURCE-ONLY IMPLEMENTATION — NO DOCKER OR DATABASE OPERATIONS AUTHORIZED.**
