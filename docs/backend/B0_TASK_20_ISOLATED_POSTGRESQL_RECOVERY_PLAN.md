# B0 Isolated PostgreSQL Recovery Plan

**Task date:** 2026-12-08  
**Scope:** Read-only technical investigation and planning for the incomplete B0 PostgreSQL integration gates.  
**Execution status:** PLANNING ONLY — NO DOCKER OR DATABASE OPERATIONS PERFORMED

## 1. Decision and scope

This report plans a future, separately authorized recovery. It does not execute or authorize Docker, database, migration, test, CI, Git, or network operations. No source, Docker, Compose, workflow, lockfile, environment, or migration file was changed. The only file created for Task 20 is this report.

The current B0 runtime closure remains **BLOCKED**. Static source inspection shows a guarded isolated-runner design, but it does not prove that the image builds or that PostgreSQL identity checks, migrations, tests, and cleanup work at runtime.

This report uses existing local reports as historical evidence. It does not treat them as current Docker state. No Docker inventory was attempted for this task; current live state is **NOT VERIFIED**.

## 2. Files inspected

Implementation and configuration:

- `apps/api/scripts/run-isolated-tests.mjs`
- `apps/api/Dockerfile.integration-test`
- `infrastructure/docker/compose.phase2-test.yaml`
- `infrastructure/docker/test-db/init-test-role.sh`
- `.dockerignore`
- `.github/workflows/ci.yml`
- `package.json`
- `pnpm-workspace.yaml`
- `apps/api/package.json`
- `apps/api/prisma.config.ts`
- `apps/api/prisma/schema.prisma`
- `apps/api/prisma/migrations/20261205000000_initial/migration.sql`
- `apps/api/src/config/environment.validation.ts`
- `apps/api/vitest.config.integration.ts`
- `apps/api/test/integration/setup.ts`
- `apps/api/test/integration/test-database.ts`
- `apps/api/test/integration/test-database.identity.integration-spec.ts`
- `apps/api/test/ci-workflow.policy.spec.ts`

Relevant existing reports:

- `docs/backend/BACKEND_PHASE_1B_B0_CLOSURE_REPORT.md`
- `docs/backend/BACKEND_PHASE_1B_B0_IMPLEMENTATION_REPORT.md`
- `docs/backend/BACKEND_PHASE_1B_B0_CI_READINESS_REPORT.md`
- `docs/backend/BACKEND_PHASE_1B_B0_PROTECTED_RESOURCE_VERIFICATION.md`
- `docs/backend/B0_LOCAL_HYGIENE_TASK_16_FINAL_REASSESSMENT_REPORT.md`
- `docs/backend/B0_LOCAL_HYGIENE_TASK_17_PUBLIC_SAFE_COPIES_REPORT.md`
- `docs/backend/B0_LOCAL_HYGIENE_TASK_18_GITIGNORE_HARDENING_REPORT.md`
- `docs/backend/B0_LOCAL_HYGIENE_TASK_19_TYPESCRIPT_PRETTIER_DIAGNOSTICS_REPORT.md`
- `docs/backend/B0_LOCAL_HYGIENE_TASK_19B_CORRELATION_ID_TYPE_FIX_REPORT.md`

Actual `.env` files, credentials, database contents, and Docker resource details beyond historical report text were not accessed.

## 3. Current B0 gate status

| Gate | Status | Evidence and limitation |
|---|---|---|
| Approved integration image build and label verification | **BLOCKED / NOT VERIFIED** | The closure report records a 300-second timeout and no successful image verification. A separate later historical inventory report also records the image as absent. No image was checked or built for Task 20. |
| PostgreSQL identity and privilege checks | **NOT RUN** | The guarded runner was not executed in the recorded recovery attempt. Static code verifies identity before migrations, but there is no runtime result. |
| Migrations | **NOT RUN** | No Task 20 database or migration operation was performed. |
| Real PostgreSQL integration suite | **NOT RUN** | No Task 20 integration test was run and no live test counts exist. |
| Exact-project cleanup | **NOT RUN** | Static cleanup logic exists; its runtime behavior has not been demonstrated. |
| Protected-resource post-run comparison | **NOT VERIFIED for current state** | Historical reports disagree about when a later inventory was taken; see Section 4. No live inventory was queried for Task 20. |
| GitHub Actions | **NOT RUN / BLOCKED** | Existing reports state the workspace has no `.git` metadata or approved remote. No Git or CI operation was performed for Task 20. |
| TypeScript issue from Task 19 | **RESOLVED separately** | Task 19B reports the targeted type correction and API TypeScript check passed. It does not close any B0 runtime gate. |

## 4. Build-timeout investigation

### 4.1 Observed build design

The inspected integration Dockerfile is single-stage:

1. Starts from `node:20.20.2-bookworm-slim` (tag only; no digest is pinned in the Dockerfile).
2. Installs OpenSSL with `apt-get`.
3. Enables Corepack.
4. Copies the build context with `COPY . .`.
5. Runs `pnpm install --filter api... --frozen-lockfile`.
6. Runs Prisma generation.
7. Starts `scripts/run-isolated-tests.mjs` as the container command.

The workspace root pins `pnpm@9.15.9`; the Docker dependency installation uses `--frozen-lockfile`. The Compose PostgreSQL image is pinned to `postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f` and declares `linux/amd64`.

The `.dockerignore` excludes `.git`, `.npmrc`, `.env*`, `node_modules`, common build/cache folders, local database files, and local data directories. A historical implementation report described a roughly 4.66 MB context. That small recorded context does not establish that context transfer caused the timeout.

### 4.2 Historical evidence and competing explanations

The Dec 7 closure report records that the approved build was wrapped in a 300-second deadline, stopped during the frozen-lockfile install, showed 338 of 525 packages downloaded at last output, and exited 124 with `ETIMEDOUT`. That is evidence of an external wrapper/client deadline; the Dockerfile itself declares no 300-second timeout.

An earlier implementation report describes a different attempt in which dependency installation and Prisma generation completed, followed by a stall at image export and later Docker request timeouts. The reports do not establish that both descriptions refer to the same build attempt. They should be treated as evidence of multiple or differently observed attempts, not combined into one definitive failure sequence.

| Hypothesis | Confidence | Reasoning |
|---|---:|---|
| The 300-second limit was imposed by the external command wrapper, not by Dockerfile logic. | **High** | The closure report explicitly records a timeout wrapper, `ETIMEDOUT`, and exit 124; no Dockerfile timeout is present. |
| Network/package downloads contributed to the specific 338/525 install stall. | **Medium** | The last visible progress was package download progress. No network trace, package-specific error, or complete log proves a network fault. |
| A separate attempt experienced an image-export or Docker daemon stall. | **Medium** | The older implementation report records that stage, but the relationship to the 300-second attempt is not established. |
| Context size was the primary cause. | **Low** | The historical context was reported as small and `.dockerignore` excludes common bulky directories; no measured transfer timing identifies context as the cause. |
| Lack of Docker layer caching could make retries repeat expensive install work. | **High** | `COPY . .` precedes dependency installation, so any non-ignored context change invalidates that layer. The Dockerfile has no explicit package-store cache mount. |

There are two distinct installation paths in the current workflow: a host `pnpm install --frozen-lockfile`, then an install inside the runner image. These are separate installs and may repeat package work/downloads; the host pnpm cache does not automatically prove reuse by the Docker build. Whether the host install is needed for the integration job should be confirmed before a separately authorized workflow change.

### 4.3 Missing measurements

The following are not established for a future build attempt:

- Current Docker context, daemon, builder, and image-cache state.
- Current Docker Desktop VM free storage and resource pressure. Historical host free space and aggregate cache values do not prove free capacity inside the VM.
- Per-stage timings, package/download progress after the last visible line, and the complete untruncated output from the timed-out build.
- Whether a network stall, registry delay, BuildKit export issue, or Docker daemon issue was the decisive cause.
- Whether the tag-only Node base image resolves to the same digest as the historical attempt.
- Whether a successful image with the required label currently exists.

No build, pull, or Docker inventory command was run in Task 20 to collect these measurements.

## 5. Staged recovery plan for future separate authorization

All commands below are **proposed examples only — NOT EXECUTED**. Execution requires explicit authorization for the relevant stage. Commands involving Docker or cleanup must not be used against any protected resource.

### Stage A — Preflight

1. Obtain owner approval for the specific local Docker context, the exact build, disposable integration run, and cleanup. Confirm the selected context is the intended local engine; do not switch contexts as part of this plan.
2. Verify Docker client/server availability and record only the context and non-sensitive version/resource metadata:

   ```powershell
   docker context show
   docker version --format '{{.Client.Version}}|{{.Server.Version}}|{{.Server.Os}}|{{.Server.Arch}}'
   docker info --format 'Memory={{.MemTotal}}|DockerRoot={{.DockerRootDir}}'
   docker system df
   Get-CimInstance Win32_OperatingSystem | Select-Object TotalVisibleMemorySize,FreePhysicalMemory
   Get-PSDrive -Name C | Select-Object Name,Free,Used
   ```

   The last two commands are host-level measurements. `docker system df` is aggregate; do not use `docker system prune` or any cache cleanup. Docker Desktop VM free space remains a distinct measurement and must not be inferred from host free space.
3. Check required files and lockfile presence without opening environment files:

   ```powershell
   Test-Path .\apps\api\Dockerfile.integration-test
   Test-Path .\infrastructure\docker\compose.phase2-test.yaml
   Test-Path .\infrastructure\docker\test-db\init-test-role.sh
   Test-Path .\pnpm-lock.yaml
   pnpm --version
   ```

   Confirm the expected package-manager version is `9.15.9`. The image build's `--frozen-lockfile` is the authoritative dependency/lockfile consistency check; do not update dependencies or the lockfile to make the build pass.
4. Confirm the runner's required inherited environment conditions by checking **names only**, never values. The host runner requires `NODE_ENV=test` and rejects inherited `B0_RUN_ID`, `TEST_DATABASE_NAME`, `B0_BOOTSTRAP_PASSWORD`, `B0_TEST_APP_PASSWORD`, `DATABASE_URL`, `REDIS_URL`, `TEST_DATABASE_URL`, `TEST_REDIS_URL`, and `B0_INTEGRATION_CONTAINER`. Do not print the process environment.
5. Verify the exact base and PostgreSQL images. The Dockerfile uses `node:20.20.2-bookworm-slim` without a pinned digest, so there is no source-declared expected Node digest. Record the locally resolved identity and stop if the owner requires a fixed digest before building:

   ```powershell
   docker image inspect --format '{{.Id}}|{{json .RepoDigests}}' node:20.20.2-bookworm-slim
   ```

   If the Node image is absent, do not let an implicit build pull decide the base image; obtain explicit approval for the exact tag or a separately authorized Dockerfile digest pin. If approved to pull the existing tag:

   ```powershell
   docker pull node:20.20.2-bookworm-slim
   ```

   Verify the pinned PostgreSQL image is locally available. If absent, stop until an owner explicitly authorizes pulling this exact digest; do not pull a floating tag:

   ```powershell
   docker image inspect --format '{{.Id}}|{{json .RepoDigests}}' postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f
   ```

   If and only if a separate authorization permits the pull:

   ```powershell
   docker pull postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f
   ```

6. Record a protected-resource baseline using names and container status/health only. Require exact-name matching and do not request IDs, environment, mounts, logs, or database details:

   ```powershell
   docker ps --all --filter "name=amir-chat-postgres-1" --format "{{.Names}}|{{.Status}}"
   docker ps --all --filter "name=amir-chat-redis-1" --format "{{.Names}}|{{.Status}}"
   docker ps --all --filter "name=amir-chat-phase2-test-postgres-1" --format "{{.Names}}|{{.Status}}"
   docker network ls --filter "name=amir-chat_default" --format "{{.Name}}"
   docker network ls --filter "name=amir-chat-phase2-test_internal" --format "{{.Name}}"
   docker volume ls --filter "name=amir-chat_postgres_data" --format "{{.Name}}"
   docker volume ls --filter "name=amir-chat_redis_data" --format "{{.Name}}"
   docker volume ls --filter "name=amir-chat-phase2-test_pgdata" --format "{{.Name}}"
   ```

   These exact protected names must never be passed as targets to a lifecycle, cleanup, or volume command. If the baseline differs from the owner's approved baseline, stop before building or running.
7. Before running the tests, approve a resource threshold appropriate to the host. If available disk or memory is inadequate or Docker reports storage errors, stop. Do not reclaim space through broad cleanup.

### Stage B — Build the runner image

The intended local build command, from the workspace root, is:

```powershell
docker build --progress=plain --file apps\api\Dockerfile.integration-test --label org.amir-chat.b0.integration=approved --tag amir-chat-b0-integration:ci .
```

Use an owner-approved supervisor with a **30-minute hard deadline** and continuous plain-progress logging. The previous five-minute wrapper did not provide enough time to establish whether install, Prisma generation, or export would complete. Emit progress to a restricted local log file; review and redact before sharing it. Do not use verbose environment dumps, shell tracing, secret build arguments, or a command that prints credentials.

Diagnostic interpretation:

- Record the last completed Dockerfile stage and the last package/download progress line.
- Repeated package progress with no advancement suggests a download or registry stall, but is not proof by itself.
- A completed install followed by a stalled export points to a different stage than the 338/525 report; retain that distinction.
- A daemon/client error, disk error, or image-export stall should stop the attempt and be preserved as evidence; do not retry blindly.
- Stop on any unexpected protected-resource change, resource threshold violation, authentication prompt, or evidence that the build context contains secrets.
- On timeout or failure, do not run `prune`, broad cleanup, or a second build until the failure and resource state have been reviewed.

After a successful build, verify the local image ID and required label, without inventing or assuming a digest:

```powershell
docker image inspect --format '{{.Id}}|{{index .Config.Labels "org.amir-chat.b0.integration"}}' amir-chat-b0-integration:ci
docker image inspect --format '{{.Id}}|{{json .RepoDigests}}' amir-chat-b0-integration:ci
```

Require label value `approved`. Record the returned image identity as evidence. The Dockerfile pins the Node version tag but not its digest; record the resolved base image identity during the approved build and decide separately whether digest pinning is required. Do not silently change the Dockerfile or dependency versions as part of recovery.

Caching improvement for a separately authorized change: copy dependency manifests and lockfiles before the full source tree, perform the frozen install, then copy remaining source. Include all workspace manifests needed by pnpm and the Prisma schema/configuration plus any source imported by Prisma config before Prisma generation. This may allow source-only edits to reuse the dependency layer. It is a proposal only; validate it in an approved code-change task, and do not alter the lockfile or dependency versions.

### Stage C — Isolated PostgreSQL execution

1. Use only the package script that invokes the guarded runner; do not hand-build a Compose project or supply a custom project ID. The runner generates a fresh `amir-b0-<32 hex>` identity, derives a run-specific database name, creates two temporary random credentials, disables Compose's default `.env` lookup, uses the explicit temporary env file, and rejects inherited B0/database/Redis variables.
2. Run only with explicit test mode:

   ```powershell
   $env:NODE_ENV = 'test'
   pnpm --filter api test:integration
   if ($LASTEXITCODE -ne 0) { throw "Isolated integration run failed with exit code $LASTEXITCODE" }
   ```

   The exact host command is `pnpm --filter api test:integration`. It invokes the runner; do not run Prisma migrations or Vitest directly on the host.
3. The Compose configuration is intended to create only a project-scoped PostgreSQL service, an internal network, and a project-scoped `pgdata` volume. It publishes no host port. It uses the pinned PostgreSQL digest and waits for PostgreSQL health. The integration container is run with `--rm` and without starting dependencies a second time.
4. The initialization script creates `b0_test_app` separately from `b0_bootstrap`. Static code gives the application identity no superuser, database/role-creation, replication, inheritance, or RLS-bypass privileges. The application identity receives access only to the run-specific database and its public schema.
5. Require identity/privilege verification to pass **before** migration. The runner's sequence is `verifyIdentity()`, then `prisma migrate deploy`, then Vitest. Its identity query checks the database, user/session user, owner, elevated role flags, PUBLIC CONNECT, and access outside the run database. Any mismatch must abort before migrations.
6. The current integration config selects `test/integration/**/*.integration-spec.ts`; the inspected source contains one matching spec with two test cases. The runner currently requires a nonzero test count, all reported tests passed, zero failures, and zero pending/todo tests. It does **not** enforce a fixed expected count: it accepts any total of at least one. For the inspected suite snapshot, the captured runner output must therefore show exactly **2/2 passed and 0 skipped**, and there must be no unexpected test files. If the suite changes before execution, re-establish and approve the expected inventory before the run. The temporary JSON report is deleted after the run; preserve the runner's count output in the restricted execution log.

   This is a known readiness gap against the requirement that the **runner itself** reject unexpected counts. Before Stage C, obtain separate authorization for a narrow runner hardening change that compares the JSON test total to the approved expected suite count (currently two), or explicitly accept that an independent post-run check—not the runner—enforces the exact count. Do not claim the current runner rejects unexpected counts.
7. Do not claim a successful gate based only on static assertions or a successful image build. Preserve the test-run exit code, migration outcome, count line, run identity, cleanup result, and protected-resource comparison.

**Run-identity observability limitation:** The runner generates its project ID before startup, but the normal success line reports it only at the end. On a failure that is cleaned successfully, the ID may not be emitted. The runner's synchronous child-process calls have no explicit timeout, so an external hard kill may bypass its `finally` cleanup. Before relying on automated cancellation recovery, obtain separate approval to improve early run-ID recording and bounded process/cancellation handling, or otherwise ensure the approved supervisor allows the runner's cleanup path to finish. Do not guess a project ID after a timeout.

### Stage D — Cleanup and reconciliation

On normal completion, the current runner's `finally` block inspects resources labeled with the generated Compose project, checks that only expected services/volumes/networks exist, and invokes exact-project Compose cleanup with `down --volumes --timeout 10`; it then verifies that no project resources remain and removes its temporary environment directory. This is static behavior, not a verified runtime result.

Required post-run steps:

1. Record cleanup output and confirm the exact run project has no remaining containers, network, or volume.
2. Repeat the Stage A protected-resource inventory with the same names-only/status-only format. Compare against the pre-run baseline. Any difference requires stopping and owner review; do not repair protected resources as part of B0 cleanup.
3. Preserve a restricted log containing the run ID, image identity, exit status, migration/test count summary, cleanup verification, and before/after protected-name/status comparisons. Do not include temporary credential values or raw environment output.
4. Do not run broad `docker compose down`, `docker system prune`, `docker volume prune`, or any command targeting the protected names.

If the run times out, is cancelled, or cleanup fails:

- Stop further build/test attempts. Do not assume the `finally` block ran.
- Use only a recorded exact `amir-b0-<32 hex>` project identity and the precise Compose file to inspect that project's labels and resource names; do not inspect environment variables, logs containing connection strings, or database contents.
- If the identity or temporary Compose env-file path is unavailable, do not guess. Escalate for owner-approved recovery.
- A manual fallback, **only after the exact run ID, env-file path, and ownership have been verified and separately approved**, is:

  ```powershell
  docker compose --env-file "<verified temporary compose env file>" --file infrastructure\docker\compose.phase2-test.yaml --project-name "<verified amir-b0-32-hex-run-id>" down --volumes --timeout 10
  ```

- Verify only that exact project's resources are gone, then repeat the protected-resource comparison. If the cleanup command fails or any protected baseline entry differs, stop. Never compensate with prune or by removing resources based only on a guessed name.

### Stage E — CI path

Static inspection of the current `.github/workflows/ci.yml` found:

- `api-postgres-integration` runs on `ubuntu-latest` and has `timeout-minutes: 30`.
- Workflow permissions are explicitly `contents: read`.
- The job performs a frozen-lockfile host install, pulls the pinned PostgreSQL digest, builds the labeled integration image, and invokes `pnpm --filter api test:integration` with `NODE_ENV: test`.
- No explicit `${{ secrets.* }}` reference is present in the inspected workflow.
- The workflow also has a separate Windows job for unit/E2E and web/admin build tasks; no workflow run was performed.

The older CI-readiness report says the workflow lacked an explicit permissions block and job timeout, and that the host runner did not reject four Compose interpolation variables. Those statements are stale relative to the files inspected for Task 20: the current workflow has `contents: read` and a 30-minute timeout, and the current runner rejects `B0_RUN_ID`, `TEST_DATABASE_NAME`, `B0_BOOTSTRAP_PASSWORD`, and `B0_TEST_APP_PASSWORD`, as well as the database/Redis URL variables and `B0_INTEGRATION_CONTAINER`. This static correction does not certify CI execution.

Before any CI execution:

1. Obtain an owner-approved checkout of the intended existing Git repository, branch, and commit. The current workspace has no `.git` metadata or approved remote in the existing evidence; Task 20 did not recheck or create either.
2. Keep workflow permissions least-privilege (`contents: read`) unless a separately reviewed need is established.
3. Review hosted-runner token settings and fork-PR policy in the approved repository; repository settings were not accessible through this read-only task.
4. Review whether private package-registry authentication is required. `.npmrc` contents were not read, and the workflow has no explicit registry-secret mapping.
5. Account for the 30-minute job deadline and the runner's lack of per-child `spawnSync` timeouts. A 30-minute job can terminate a hung child before cleanup completes. Any timeout increase, cancellation handler, or cleanup workflow is a separate approved change; do not claim `if: always()` alone can recover an unknown run ID.
6. Use CI logs to verify image build identity, generated run identity, pre-migration identity checks, migration result, exact expected test counts, cleanup, and post-run protected resource state on the CI host. Do not infer success from a green build step alone.
7. Trigger CI only after separate authorization and only through the approved repository. No GitHub Actions workflow was triggered here.

## 6. Protected-resource boundaries

The following names are explicitly protected and must not be stopped, restarted, removed, recreated, inspected for contents/environment, or modified:

- Containers: `amir-chat-postgres-1`, `amir-chat-redis-1`, `amir-chat-phase2-test-postgres-1`
- Networks: `amir-chat_default`, `amir-chat-phase2-test_internal`
- Volumes: `amir-chat_postgres_data`, `amir-chat_redis_data`, `amir-chat-phase2-test_pgdata`

Only the unique runner project and its own temporary volume/network are within a future, separately authorized cleanup scope. The pinned integration image is not a protected database resource, but image removal or cache cleanup is still outside this plan.

Historical inventory reconciliation: the closure report says it did not collect an after-inventory immediately after the timed-out build. A separate Dec 7 protected-resource verification report records a read-only snapshot in which the named protected containers were running/healthy and the named networks/volumes were present, and the integration image was absent. The document set does not establish that snapshot as a same-command, immediate post-timeout inventory, nor does it establish current state. Therefore, the Task 20 live status remains **NOT VERIFIED**. Future recovery must capture paired pre-run and post-run inventories.

## 7. Risk register

Likelihood reflects the current design and historical evidence, not a measured runtime probability.

| Risk | Evidence | Likelihood | Impact | Mitigation | Owner approval required? |
|---|---|---:|---:|---|---|
| Protected resource collision | Protected Compose projects already exist; the runner uses a random project and checks project-labeled resources, but current inventory is not live-verified. | Low | Critical | Capture paired exact-name baselines; preserve unique generated project; stop on any unexpected baseline difference; never use broad cleanup. | **Yes** — approve local Docker execution and baseline. |
| Production/development database use | Host runner rejects inherited database/Redis URLs; container validation constrains the URL to the internal `postgres` service and run-specific database; no host port is published. | Low | Critical | Keep guards enabled; require `NODE_ENV=test`; use only runner-generated config; verify identity before migration; never pass a real DB URL. | **Yes** — approve disposable DB execution. |
| Bootstrap/application credential confusion | Bootstrap and app identities are separate; credentials are randomly generated; app role is restricted. No runtime test has verified bootstrap behavior. | Low–Medium | High | Use temporary generated values only; verify `b0_test_app` identity and privilege assertions before migrations; do not log values. | **Yes** — approve disposable credential generation and test. |
| Incomplete cleanup after timeout/cancellation | Cleanup is in `finally`, but child `spawnSync` calls have no explicit timeout; a hard process/job termination may bypass cleanup. Run ID is normally emitted only on success or some cleanup failures. | Medium | High | Approve early run-ID observability and bounded termination handling before relying on cancellation; capture ID; exact-project-only recovery; verify project is empty. | **Yes** — approve runner changes and any manual cleanup. |
| Docker resource exhaustion | Previous build increased aggregate BuildKit cache in a later historical report; Docker VM free storage is not established by host disk values. | Medium | High | Preflight host/daemon capacity against owner-approved thresholds; record aggregate usage; stop on low capacity; no prune or automatic cleanup. | **Yes** — approve resource threshold and build. |
| Network/package-download stalls | Specific 300-second attempt ended during package download progress; no package-level logs or network measurements establish cause. | Medium–High | Medium–High | Plain progress, restricted logs, longer bounded deadline, distinguish install/export stages, stop on repeated no-progress; no blind retries. | **Yes** — approve build and any network pull. |
| Unexpected integration test count | Runner accepts any total of at least one, although the inspected suite has two tests; JSON report is deleted after counting. | Medium | Medium–High | Separately authorize an expected-count guard or require a documented independent comparison of the captured count to the reviewed suite inventory. | **Yes** — approve runner hardening or explicit external gate. |
| CI cancellation | Workflow timeout is 30 minutes; runner has no explicit child-process timeout or signal cleanup protocol. | Medium | High | Review cancellation behavior; make run ID available before startup; bound children; verify cleanup and baseline even after cancellation. | **Yes** — approve CI trigger and any workflow change. |
| Secrets appearing in logs | Runner redacts database URL/password values and `.dockerignore` excludes `.env*` and `.npmrc`; host CI install may still depend on registry configuration not inspected here. | Low–Medium | Critical | Never enable shell tracing or dump environment; restrict logs; preserve only redacted output; review registry/auth requirements without exposing values. | **Yes** — approve any secret/registry configuration. |

## 8. Stop conditions and rollback boundaries

Stop before execution if the owner has not authorized the exact stage, the Docker context is unexpected, the protected baseline differs, required image/configuration is absent, a digest differs, inherited environment guards fail, resource thresholds are not met, or private registry requirements are unclear.

Stop during build/run on an unexpected protected-resource change, ambiguous database identity, any privilege assertion failure, migration failure, missing/invalid test report, a count other than the approved expected inventory, skipped/pending/failing tests, secret exposure, Docker storage failure, command timeout, or cleanup failure.

The only planned rollback is cleanup of resources verified to belong to the exact unique B0 Compose project. Do not remove or repair any protected resource, prune images/caches, alter persistent project files, or delete an image as part of this plan. A timeout without a confirmed run ID is an escalation condition, not permission to guess.

## 9. Outstanding unknowns

- Current Docker context/engine health, protected-resource state, image cache, and runner-image presence.
- Current Docker Desktop VM disk availability and current resource headroom.
- Exact relationship between the 338/525 install timeout and the separately reported image-export stall.
- Whether package registry/network behavior or Docker export was the dominant cause.
- Current resolved digest of the tag-only Node base image.
- Runtime behavior of the bootstrap script, identity query, migrations, Vitest JSON counters, and cleanup.
- Whether the two-test integration inventory has changed since inspection.
- Whether the approved CI repository requires private registry credentials and how its token/fork-PR policies are configured.
- Whether the later historical protected-resource snapshot was intended as the post-timeout inventory; it cannot be treated as current evidence.
- Whether a separately approved runner change is needed to persist the run ID early and enforce process-level timeouts.

## 10. Files changed and final status

**Created:** `docs/backend/B0_TASK_20_ISOLATED_POSTGRESQL_RECOVERY_PLAN.md` only.  
**Source/configuration changes:** None.  
**Docker, database, SQL, migration, test, build, Git, CI, and network operations:** None.

**Final status: PASS WITH LIMITATIONS** — the staged recovery plan and risk controls are documented from inspected source and historical reports. Runtime readiness remains unproven, current Docker/protected-resource state is not verified, and the historical timeout cause and inventory timing remain uncertain.

**EXECUTION STATUS: PLANNING ONLY — NO DOCKER OR DATABASE OPERATIONS PERFORMED**
