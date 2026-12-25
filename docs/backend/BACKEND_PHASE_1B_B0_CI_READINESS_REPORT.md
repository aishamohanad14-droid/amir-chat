# Backend Phase 1B / B0 CI Readiness Report

**Date:** 2026-12-07  
**Mode:** Read-only inspection and execution planning  
**Overall decision:** **BLOCKED — CI execution not authorized or currently possible**

## 1. Executive decision

The existing workflow has an Ubuntu PostgreSQL integration job with a pinned PostgreSQL image, frozen-lockfile installation, explicit `NODE_ENV=test`, and the guarded integration runner. Static inspection shows meaningful isolation protections: a generated Compose project, a private project network, a temporary PostgreSQL instance, database identity/privilege checks before migrations, skipped/pending test rejection, and exact-project cleanup with post-cleanup verification.

The workflow has **not** been run and is not certified as working. GitHub execution is **BLOCKED** because the workspace has no `.git` metadata, so its branch, commit, remote, repository access, and working-tree status cannot be established. No repository or remote was created or contacted.

One runner safeguard needs owner attention before treating temporary credentials as guaranteed: the host runner inherits `process.env` for Compose while also passing a temporary `--env-file`. The script does not reject or remove inherited `B0_RUN_ID`, `TEST_DATABASE_NAME`, `B0_BOOTSTRAP_PASSWORD`, or `B0_TEST_APP_PASSWORD`. Compose shell-environment variables can take precedence over values in the explicit env file. The Compose project name remains independently generated and the database URL is constrained to the isolated `postgres` service, but inherited values could defeat the intended fresh-credential/run-identity guarantee or make the run fail closed. No code change was made.

**B0 remains INCOMPLETE — BLOCKERS REMAIN.** Do not trigger GitHub Actions, run migrations, or run integration tests until an owner provides an approved repository checkout and approves the readiness gaps and execution plan.

## 2. Git repository and remote status

| Finding | Result | Classification |
|---|---|---|
| `.git` at `C:\Users\HP\Desktop\amir\amir-chat\.git` | `Test-Path` returned `False` | **BLOCKED** |
| Existing GitHub remote | Cannot be determined without Git metadata | **BLOCKED** |
| Current branch and commit | Cannot be identified | **BLOCKED** |
| Working-tree cleanliness | Cannot be established | **NOT VERIFIED** |
| GitHub account/repository access | Not inferred or tested | **NOT VERIFIED** |
| Push, PR, workflow trigger | Not performed | **NOT RUN** |

Prior recorded commands `git -C C:\Users\HP\Desktop\amir\amir-chat rev-parse --show-toplevel` and `git -C C:\Users\HP\Desktop\amir\amir-chat remote -v` both returned exit 128 (`not a git repository`). They were not repeated after the direct `.git` check. Per instruction, the GitHub execution path stops here. No Git repository, branch, remote, or publication was created.

## 3. CI workflow inspection

Inspected `.github/workflows/ci.yml`:

| Item | Static finding | Classification |
|---|---|---|
| Triggers | `push` and `pull_request`; no `workflow_dispatch` | **PASS** — trigger configuration identified |
| Ubuntu integration job | `api-postgres-integration` uses `ubuntu-latest` | **PASS** — hosted Ubuntu runner declared |
| Dependency install | `pnpm install --frozen-lockfile` | **PASS** |
| PostgreSQL image | Pulls `postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f` | **PASS** — digest pinned |
| Integration image | Builds `apps/api/Dockerfile.integration-test` with label `org.amir-chat.b0.integration=approved` | **PASS** — declared build step |
| Integration invocation | `pnpm --filter api test:integration`, with `NODE_ENV: test` | **PASS** — guarded entrypoint and required host mode configured |
| Actual workflow/build/test result | No workflow was triggered | **NOT RUN** |
| Repository secrets | No `${{ secrets.* }}` references in this workflow | **PASS** — no explicit repository secret consumption |
| `GITHUB_TOKEN` scope | `actions/checkout@v4` receives its implicit token; workflow has no explicit `permissions:` block | **NOT VERIFIED** — effective access depends on repository settings, which cannot be inspected |
| Private package registry authentication | No workflow secret reference or registry-auth step is present; `.npmrc` contents were not read | **NOT VERIFIED** — whether a checked-out `.npmrc` or private registry credential is required is unknown |
| Job timeout | No `timeout-minutes` set; runner child processes also have no explicit `spawnSync` timeout | **NOT VERIFIED** — a stalled command could rely on the hosted-runner default timeout and might not reach script cleanup |

The workflow also defines a Windows job for frozen-lockfile install, API unit and E2E tests, and web/admin builds. Both jobs are declared on GitHub-hosted runner labels; this is static YAML evidence, not proof of actual runner provisioning or execution.

## 4. Integration isolation and safeguards

Inspected `apps/api/scripts/run-isolated-tests.mjs`, its declaration, the integration Compose file and bootstrap script, integration environment validation, setup, identity test, Vitest integration configuration, API package scripts, Dockerfile, and `.dockerignore`.

| Safeguard | Evidence | Classification |
|---|---|---|
| Unique Compose project | `randomBytes(16)` creates `amir-b0-<32 hex>`; project name is passed explicitly. Existing resources with the generated project label are rejected before startup. | **PASS** — static implementation |
| Temporary credentials | Two 32-byte random values are created and written with exclusive file creation and mode `0600`; Windows falls back to inherited user ACLs. Temporary directory is removed in `finally`. | **BLOCKED** — intended generation is present, but inherited Compose environment variables listed below are not rejected/scrubbed |
| `.env` handling | Host Compose environment sets `COMPOSE_DISABLE_ENV_FILE=1`; the runner uses an explicit temporary `--env-file`. `.dockerignore` excludes `.env*` and `.npmrc`. No `.env` was read. | **PASS** — static configuration |
| Environment-variable precedence | Runner passes `{...process.env, COMPOSE_DISABLE_ENV_FILE: '1'}` to Compose. It forbids inherited database/Redis URLs and `B0_INTEGRATION_CONTAINER`, but does not forbid the four interpolation variables named in the executive summary. Shell variables may shadow the explicit env file. | **BLOCKED** — add an approved clean-environment guard or explicitly remove those keys before Compose |
| PostgreSQL image | Compose specifies the exact pinned digest and `linux/amd64`; host runner checks that digest is present and does not pull it. CI workflow pulls the same digest before building/running. | **PASS** — static configuration |
| Runner image approval | Host runner requires the `org.amir-chat.b0.integration=approved` label. The previous protected-resource verification found `amir-chat-b0-integration:ci` absent; this task did not recheck or build it. | **BLOCKED** — prerequisite absent in last verified state |
| Network / project separation | Compose uses only the project-scoped `test_internal` network with `internal: true`; no host ports are published. Project-scoped `pgdata` is used. Services are only `postgres` and `integration`. | **PASS** — static configuration |
| Development/Phase 2.1 database access | Host runner rejects inherited `DATABASE_URL`, `REDIS_URL`, `TEST_DATABASE_URL`, and `TEST_REDIS_URL`. Container validation rejects `DATABASE_URL`, `REDIS_URL`, and `TEST_REDIS_URL`, and requires `TEST_DATABASE_URL` to use host `postgres`, port 5432, user `b0_test_app`, and the run-specific database. The internal network has no route to the two protected Compose networks. | **PASS** — static isolation controls; no live integration attempted |
| Bootstrap role restrictions | `init-test-role.sh` verifies the fresh database/bootstrap identity, revokes PUBLIC CONNECT on the disposable databases, then creates `b0_test_app` without superuser, database/role creation, replication, inheritance, or RLS-bypass privileges. SQL errors are suppressed from output. | **PASS** — static implementation; script execution **NOT RUN** |
| Identity before migrations | `runVerifiedIntegrationSequence` awaits identity verification before `prisma migrate deploy`. The query checks database/user/session/owner, privileges, PUBLIC CONNECT, and access outside the run database. | **PASS** — static order and assertions; runtime **NOT RUN** |
| Test result / skipped / pending handling | Vitest runs with JSON reporter. The runner requires `numTotalTests >= 1`, `numPassedTests === numTotalTests`, zero failures, and zero `numPendingTests + numTodoTests`; it prints passed/total/skipped. | **PASS** — static guard; actual reporter output and counter mapping **NOT VERIFIED** because tests were not run |
| Exact-project cleanup | A `finally` block inspects resources under the generated project, rejects unexpected services/volumes/networks, runs `docker compose down --volumes` only with the explicit project and Compose file, then verifies no project resources remain. The temporary env file is removed. | **PASS** — static implementation; cleanup execution **NOT RUN** |
| Protected local Docker resources | The CI workflow targets `ubuntu-latest`, not this Windows Docker Desktop host; Compose has no shared network or published ports to the protected projects. | **PASS** — static topology; no CI runtime |

The workflow does not reference application/database secrets. `actions/checkout` uses GitHub's implicit token, and the repository's token permissions cannot be assessed without an accessible repository. The intended temporary values are generated by the runner, but the environment-precedence gap means they are not guaranteed when the host process already contains matching B0 interpolation variables. This does not change the explicit `postgres` hostname or attach the test project to the protected networks, but it weakens the guarantee of fresh credentials and a host-generated test identity.

## 5. Missing prerequisites and risks

1. **BLOCKED — no Git checkout/remote.** Cannot identify an approved repository, branch, commit, or clean tree. The workflow can only be triggered by an approved push or PR; no manual trigger exists.
2. **BLOCKED — B0 image absent in last verified state.** The Ubuntu job must build the approved runner image successfully before the guarded runner can use it. It has not been built successfully in the prior recovery.
3. **BLOCKED — inherited interpolation values are not guarded.** Before relying on fresh credentials, an owner-approved change should either reject the four `B0_*`/database-name variables at host startup or run Compose with a deliberately sanitized environment. Do not rely solely on temporary env-file values taking precedence.
4. **NOT VERIFIED — GitHub token scope.** Confirm repository-level default token permissions are read-only, or approve a narrowly scoped `permissions: contents: read` workflow declaration. No repository settings were inspected.
5. **NOT VERIFIED — bounded execution/cleanup under a hang.** The workflow has no explicit job timeout, and the runner's synchronous child-process calls do not specify a timeout. A forced job termination may prevent its `finally` cleanup from completing. A future approved change should set a bounded job duration and define a safe cleanup response for command timeout.
6. **NOT VERIFIED — runtime acceptance.** No CI run exists for this task; actual image build, identity/privilege query, migration, test counts, and cleanup have no new evidence.
7. **NOT VERIFIED — Vitest JSON runtime schema.** The code checks pending/todo counters and total/pass/fail invariants, but this preparation did not run Vitest or validate a generated report.
8. **NOT VERIFIED — private registry authentication.** The workflow has no explicit secret mapping; `.npmrc` contents and remote repository configuration were not inspected, so private package access requirements cannot be established.
9. **NOT VERIFIED — potential fork-PR risk.** The `pull_request` trigger can execute PR code on hosted runners. No explicit repository secrets are referenced, but review repository token permissions and branch protections before accepting untrusted changes.

## 6. Recommended execution path

1. The owner supplies access to the intended **existing** GitHub repository checkout. Do not initialize a local Git repository or create/publish a remote.
2. Identify and approve the exact branch and commit. Confirm the working tree is clean in that authorized checkout.
3. Before triggering CI, obtain owner approval to close the inherited-environment gap and verify least-privilege `GITHUB_TOKEN` permissions. Approve an explicit CI timeout/cleanup policy if required.
4. An owner-approved push or PR will trigger the existing workflow. Its Ubuntu job performs frozen-lockfile installation, pulls the pinned PostgreSQL image, builds the runner image, and invokes the guarded integration runner with `NODE_ENV=test`.
5. Review the CI logs for image build success, generated run/project identity, identity and privilege verification before migration, migration result, total/passed/failed/skipped counts, and exact-project cleanup/post-cleanup verification.
6. Mark B0 closed only after the actual guarded CI evidence passes every acceptance gate. Do not start B1 as part of this preparation.

### Exact owner approvals required

- Access to and use of the intended existing GitHub repository; approval of the checkout, branch, commit, and push/PR that will trigger CI.
- Approval for any runner environment-scrubbing guard and workflow least-privilege/timeout change before implementation.
- Confirmation whether the approved repository requires private package-registry credentials; if so, approve a job-scoped secret mechanism without committing or displaying secret values.
- Explicit approval to execute the GitHub Actions workflow and its pinned-image pull, image build, disposable database migrations, integration tests, and exact-project cleanup on the hosted Ubuntu runner.
- No local Docker Desktop restart, image rebuild, cache cleanup, or access to development/Phase 2.1 resources is requested or authorized by this report.

## 7. Commands executed and exit codes

| Command/check | Result |
|---|---|
| `Test-Path -LiteralPath C:\Users\HP\Desktop\amir\amir-chat\.git` | Exit 0; output `DOT_GIT_PRESENT=False` |
| `git -C C:\Users\HP\Desktop\amir\amir-chat rev-parse --show-toplevel` (previous recorded check; not repeated) | Exit 128; not a Git repository |
| `git -C C:\Users\HP\Desktop\amir\amir-chat remote -v` (previous recorded check; not repeated) | Exit 128; not a Git repository |
| `rg` search for `skipped|pending|numSkipped|numTodo|verifyTestDatabaseIdentity|TEST_RUN_ID|DATABASE_URL|TEST_DATABASE_URL|migrate|down|--volumes|composeArguments|assertSafeProjectResources|hasDatabasePrivilege|publicCanConnect` in API scripts/integration config | Completed; 45 matches reported; source was read-only |
| `rg` search for `secrets\.|permissions:|timeout-minutes:|NODE_ENV:|docker pull|docker build|test:integration` in `.github/workflows/ci.yml` | Completed; trigger/build/test lines found; no `secrets.*`, `permissions:`, or `timeout-minutes:` match |
| Two broad file-glob discovery searches | Tool-level 20-second timeout; narrowed to direct known-path reads; no files changed |
| `pnpm`, Docker, Compose, GitHub Actions, migrations, SQL, seeds, or tests | **NOT RUN** |

## 8. Files inspected and changed

Inspected:

- `.github/workflows/ci.yml`
- `.dockerignore`
- `apps/api/Dockerfile.integration-test`
- `apps/api/package.json`
- `apps/api/scripts/run-isolated-tests.mjs`
- `apps/api/scripts/run-isolated-tests.d.mts`
- `apps/api/src/config/environment.validation.ts`
- `apps/api/test/test-environment.ts`
- `apps/api/test/integration/setup.ts`
- `apps/api/test/integration/test-database.ts`
- `apps/api/test/integration/test-database.identity.integration-spec.ts`
- `apps/api/vitest.config.integration.ts`
- `infrastructure/docker/compose.phase2-test.yaml`
- `infrastructure/docker/test-db/init-test-role.sh`
- Prior baseline report: `docs/backend/BACKEND_PHASE_1B_B0_CLOSURE_REPORT.md`

Changed:

- Created only `docs/backend/BACKEND_PHASE_1B_B0_CI_READINESS_REPORT.md`.
- No workflow, source, dependency, lockfile, Docker, Compose, environment, database, or migration file was modified.

## Final status

**GitHub execution: BLOCKED — no `.git` metadata, branch, commit, or remote.**  
**Workflow static review: PASS with identified environment/token/timeout items requiring owner attention.**  
**Workflow execution and B0 integration evidence: NOT RUN.**  
**B0 STATUS: INCOMPLETE — BLOCKERS REMAIN.**

Stop here pending explicit owner approval.
