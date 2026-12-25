# Backend Phase 1B / B0 CI Security Hardening Report

**Date:** 2026-12-07  
**Mode:** Owner-approved, narrowly scoped CI hardening  
**Decision:** Hardening implemented and locally verified; B0 remains **INCOMPLETE — BLOCKERS REMAIN**

## 1. Executive summary

- **PASS** — The host runner now rejects inherited `B0_RUN_ID`, `TEST_DATABASE_NAME`, `B0_BOOTSTRAP_PASSWORD`, and `B0_TEST_APP_PASSWORD` before starting Docker. It reports only the variable name, never its value. The temporary `--env-file` remains authoritative, and `COMPOSE_DISABLE_ENV_FILE=1` is unchanged.
- **PASS** — Existing inherited database/Redis URL and `B0_INTEGRATION_CONTAINER` guards remain in place. Unrelated environment variables continue to be accepted.
- **PASS** — The workflow now grants only top-level `contents: read`, retains `push` and `pull_request`, and adds a 30-minute timeout to the Ubuntu integration job.
- **BLOCKED** — No timeout was added to synchronous child processes. Safely timing out Compose commands requires a larger process/resource reconciliation design. A hard GitHub job timeout can still terminate the runner before its `finally` cleanup completes; cleanup is not guaranteed under forced termination.
- **PASS** — Local build, API tests, focused type-check, lint, formatting, and workflow policy tests were executed. No Docker, GitHub Actions, migration, SQL, or integration test was run.

**B0 STATUS: INCOMPLETE — BLOCKERS REMAIN.** This work does not close B0 or authorize B1.

## 2. Issues and resolutions

| Finding                                                                                   | Resolution                                                                                                                                         | Status      |
| ----------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| Inherited run-specific environment values could shadow temporary Compose env-file values. | Reject all four names by presence, including empty values, before any Docker invocation.                                                           | **PASS**    |
| Error reporting could expose secret values.                                               | Errors include only the offending variable name; values are not interpolated or logged. Tests assert the exact safe error.                         | **PASS**    |
| Existing database/Redis URL and reserved container guards needed preservation.            | Existing guards remain and are covered by the runner tests.                                                                                        | **PASS**    |
| GitHub token permissions were implicit.                                                   | Added a single top-level `permissions` block containing only `contents: read`; a static test rejects additional or nested permission declarations. | **PASS**    |
| Integration job execution was unbounded.                                                  | Added `timeout-minutes: 30` and a static regression check.                                                                                         | **PASS**    |
| Per-command timeout could race Compose work and cleanup.                                  | No child-process timeout was added. Forced job termination can still bypass the runner’s cleanup `finally` block.                                  | **BLOCKED** |

### Environment policy

The runner rejects the four Compose interpolation variables rather than constructing a fully sanitized environment. This is fail-closed and minimal: the host process cannot silently override the generated run identity, database name, or temporary credentials. The runner still passes its explicit temporary `--env-file` to Compose and sets `COMPOSE_DISABLE_ENV_FILE=1`. Other environment variables remain available where needed.

| Case                                                           | Before                                                                                                    | After                                                                      |
| -------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| Any of the four run-specific variables is inherited            | The host environment was passed through to Compose and could take precedence over the temporary env file. | Runner fails before Docker startup, naming the variable but not its value. |
| A run-specific variable is present with an empty value         | It was not explicitly rejected.                                                                           | Presence is rejected even when the value is empty.                         |
| Unrelated environment variable is inherited                    | Passed through to Compose.                                                                                | Still passed through where needed.                                         |
| Database/Redis URL or reserved container variable is inherited | Rejected by existing guards.                                                                              | Still rejected by the preserved guards.                                    |

### Cleanup and timeout limitation

The existing cleanup remains scoped to the generated Compose project and verifies that project’s resources after `docker compose down --volumes`. Existing tests continue to exercise resource-scope rejection and identity-before-migration ordering.

The integration job’s 30-minute limit bounds hosted-runner duration, but a forced runner/job termination may prevent JavaScript `finally` from executing. A safe per-command timeout needs a follow-up design for child-process termination, determining whether Docker daemon work is still in flight, exact generated-project resource reconciliation, cleanup, and post-cleanup verification. That redesign is **BLOCKED** and was not attempted; owner approval is required before implementing it.

## 3. Files changed

- `apps/api/scripts/run-isolated-tests.mjs` — exported the host-environment assertion for testing; added fail-closed checks for the four inherited variables.
- `apps/api/scripts/run-isolated-tests.d.mts` — added the matching declaration.
- `apps/api/test/test-environment.spec.ts` — added individual, combined, empty-value, unrelated-variable, and retained-guard cases.
- `apps/api/test/ci-workflow.policy.spec.ts` — added static checks for exact token permissions, unchanged triggers, no manual dispatch, and the integration timeout.
- `.github/workflows/ci.yml` — added read-only `contents` permission and the integration job timeout.
- `docs/backend/BACKEND_PHASE_1B_B0_CI_SECURITY_HARDENING_REPORT.md` — this report.

No dependency declaration, lockfile, Prisma schema, migration, Dockerfile, Compose file, or application feature was changed.

## 4. Verification results

| Command                                                                                                                                                                                                                                                                                                                                           | Exit code | Result                                                                                                                                                                                                                                    |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------: | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `$env:NODE_ENV='test'; pnpm --filter api exec vitest run test/test-environment.spec.ts test/ci-workflow.policy.spec.ts`                                                                                                                                                                                                                           |         0 | **PASS** — 24 tests passed across 2 files.                                                                                                                                                                                                |
| `$env:NODE_ENV='test'; pnpm --filter api test`                                                                                                                                                                                                                                                                                                    |         0 | **PASS** — 70 tests passed across 9 files.                                                                                                                                                                                                |
| `pnpm --filter api build`                                                                                                                                                                                                                                                                                                                         |         0 | **PASS** — API build completed.                                                                                                                                                                                                           |
| `pnpm --filter api lint`                                                                                                                                                                                                                                                                                                                          |         0 | **PASS** — API source and tests linted.                                                                                                                                                                                                   |
| `pnpm --filter api exec oxlint --type-aware scripts/run-isolated-tests.mjs scripts/run-isolated-tests.d.mts test/test-environment.spec.ts test/ci-workflow.policy.spec.ts`                                                                                                                                                                        |         0 | **PASS** — changed API files linted. Oxlint reported the existing `no-unsafe-finally` warning at `run-isolated-tests.mjs:385`; this cleanup code was not changed.                                                                         |
| `Set-Location 'C:\Users\HP\Desktop\amir\amir-chat\apps\api'; & '.\node_modules\.bin\tsc.cmd' --ignoreConfig --noEmit --skipLibCheck --target ES2023 --module NodeNext --moduleResolution NodeNext --strict --esModuleInterop --types 'vitest/globals,node' 'test\test-environment.spec.ts' 'test\ci-workflow.policy.spec.ts'; exit $LASTEXITCODE` |         0 | **PASS** — changed API test files type-checked.                                                                                                                                                                                           |
| `Set-Location 'C:\Users\HP\Desktop\amir\amir-chat\apps\api'; & '.\node_modules\.bin\prettier.cmd' --check 'scripts\run-isolated-tests.mjs' 'scripts\run-isolated-tests.d.mts' 'test\test-environment.spec.ts' 'test\ci-workflow.policy.spec.ts' '..\..\.github\workflows\ci.yml'; exit $LASTEXITCODE`                                             |         0 | **PASS** — all changed code and workflow files pass Prettier.                                                                                                                                                                             |
| `pnpm --filter api exec tsc --noEmit --project tsconfig.json`                                                                                                                                                                                                                                                                                     |         1 | **FAIL** — the broader check reported pre-existing TS2352 errors in `src/common/middleware/correlation-id.middleware.spec.ts` at lines 19 and 26. These unrelated tests were not changed. The API build and focused type-check both pass. |

## 5. Not run and protected resources

| Operation                                                    | Status                   |
| ------------------------------------------------------------ | ------------------------ |
| GitHub Actions execution, push, or publication               | **NOT RUN**              |
| Docker build/pull, Compose, Docker state changes, or cleanup | **NOT RUN**              |
| B0 integration tests, migrations, SQL, or seeds              | **NOT RUN**              |
| Development and Phase 2.1 Docker resource inspection         | **NOT RUN** in this task |

No Docker command was issued during this task, so this task did not modify any protected container, network, volume, image, or Docker setting. Their current state was not re-verified here.

No `.env` file or secret was read. The focused runner tests call the exported environment assertion and existing pure guard helpers; they do not invoke the runner or Docker.

## 6. Remaining blockers and decision

1. **BLOCKED** — Per-command timeout and cleanup under forced termination require the separately described process/resource reconciliation design.
2. **BLOCKED** — The existing workspace has no verified GitHub execution path per the prior CI readiness report; this task did not inspect or contact GitHub.
3. **NOT RUN** — The approved integration image, migrations, database identity/privilege checks, and integration tests still lack runtime evidence.
4. **FAIL** — The broader TypeScript command reports two unrelated pre-existing test-cast errors; they were intentionally left untouched.

**Final status: B0 INCOMPLETE — BLOCKERS REMAIN.** No CI execution occurred, B0 is not closed, and B1 was not started.
