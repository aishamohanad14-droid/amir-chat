# Task24 — GitHub Actions Private CI Readiness & Security Assessment

**Task date:** 2026-12-09  
**Mode:** Strictly read-only assessment  
**Assessment status:** PASS WITH LIMITATIONS  
**CI execution readiness:** BLOCKED — changes, owner checks, and separate execution authorization are outstanding.  
**B0 status:** BLOCKED / NOT RUN — B0 is incomplete.

## 1. Executive summary

The existing GitHub Actions configuration is **technically capable** of running the B0 integration sequence on an isolated GitHub-hosted Ubuntu runner. The existing job installs the expected Node.js/pnpm versions, pulls the digest-pinned PostgreSQL image, builds the integration image, and invokes the hardened runner. That runner creates a random Compose project/database, checks its resource ownership, verifies database identity and the restricted role, applies migrations, requires the exact two named tests to pass, and attempts exact-project cleanup with post-cleanup inspection.

It is **not ready for an owner-controlled private-repository execution** without further review:

- The workflow triggers on every `push` and `pull_request`; no branch/path filters or manual dispatch are present. Connecting a repository can therefore execute the B0 job automatically.
- All Actions are referenced by mutable major tags (`@v4`), not immutable commit SHAs.
- `actions/checkout` is not configured with `persist-credentials: false`; the workflow token is limited to `contents: read`, but the checkout credential may remain available to job processes through the checkout configuration for the job’s lifetime.
- The Dockerfile’s Node base uses a mutable tag, not a digest. The runner verifies only an `approved` image label, not a source-linked image digest or attestation.
- The `pnpm` cache and checked-out source are handled by GitHub-hosted infrastructure. A private repository does not make execution local-only.
- This local workspace has **no `.git` directory**, so no local branch, remote, or repository state is available to inspect. A names-only scan found `.env` files and generated build directories; ignore rules cover these files, but local tracked/untracked status cannot be established.
- Private-repository existence, Actions policy, included minutes, billing limits, runner charges, and artifact retention are **UNKNOWN** because no account or billing access was used.

**Conclusion:** GitHub Actions appears technically viable and avoids using the constrained Windows Docker daemon, but execution readiness is **BLOCKED** pending the workflow changes and manual owner checks listed below. No repository/account/network/Git/CI/Docker operation or project modification occurred.

## 2. Scope and evidence

Read-only inspection covered:

- `.github/workflows/ci.yml`
- `apps/api/Dockerfile.integration-test`
- `infrastructure/docker/compose.phase2-test.yaml`
- `infrastructure/docker/test-db/init-test-role.sh`
- `apps/api/scripts/run-isolated-tests.mjs`
- `apps/api/package.json`, root `package.json`, `pnpm-workspace.yaml`, `pnpm-lock.yaml`
- `apps/api/vitest.config.integration.ts`
- `apps/api/test/integration/setup.ts`
- `apps/api/test/integration/test-database.identity.integration-spec.ts`
- `.gitignore` and `.dockerignore`
- Local workspace metadata presence using filesystem checks only

No secrets, environment-file contents, private keys, credentials, or remote URLs were read or printed. No Git command, network request, account page, workflow dispatch, build, pull, Docker operation, database connection, migration, or test was run.

## 3. Exact workflow audit

### Trigger behavior

`.github/workflows/ci.yml:3-5` declares unfiltered `push` and `pull_request` events. There are no branch or path filters and no `workflow_dispatch`. Therefore:

- A push to any branch or a pull request matching GitHub’s default event behavior can start this workflow.
- Both the general `pnpm` job and `api-postgres-integration` job can run automatically.
- The B0 job can consume hosted-runner minutes and access the checked-out project without a separate manual confirmation step.
- The workflow cannot currently be started as a narrowly scoped manual-only B0 run.

For pull requests, the workflow executes code from the proposed changes on the GitHub-hosted runner. The workflow does not use `pull_request_target`; the configured workflow permission is read-only and no repository secrets are referenced. This reduces privilege exposure but does not make execution of untrusted PR code risk-free: PR-controlled package scripts, build steps, tests, and Docker commands execute within the job’s runner environment and can access that job’s workspace and Docker daemon.

### Permissions and token exposure

- Workflow-level permissions at `.github/workflows/ci.yml:7-8` set `contents: read`; no write permission is declared. This is a reasonable least-privilege baseline for checkout.
- Permissions are workflow-level rather than explicitly repeated at the B0 job. No job-specific permission expansion appears.
- No GitHub secret, database secret, or other secret reference is present in the inspected workflow. The only explicit job environment value is `NODE_ENV: test` at lines 24-28 and 48-49.
- `actions/checkout@v4` is used at lines 14 and 36 without an explicit `persist-credentials` setting. The usual checkout behavior persists its token in local Git configuration during the job. With `contents: read`, this is read-only, but code or dependency scripts running after checkout may be able to read and exfiltrate that scoped token. The exact action source was not pinned or independently inspected in this read-only task.
- No `pull_request_target` or explicit secret pass-through is present. Fork-PR secret availability is governed by GitHub’s platform policies and repository settings, which were not checked. Do not add secrets to the B0 job.

### Runner isolation, resource scope, and cancellation

- `api-postgres-integration` selects `ubuntu-latest` at `.github/workflows/ci.yml:32-34`. A GitHub-hosted runner is an ephemeral hosted environment for the job; the workflow does not configure a Docker context pointing at the owner’s Windows machine. This isolates its Docker daemon/resources from the protected local Windows containers, networks, and volumes.
- The two jobs are separate GitHub-hosted jobs; no Docker state is shared between them by the workflow.
- The runner creates a 128-bit random run suffix and `amir-b0-<suffix>` project at `run-isolated-tests.mjs:182-184` and `:793-803`. It refuses an identity collision, inspects project-labelled resources, and restricts cleanup to expected services and the one project volume/network (`:557-620`, `:844-852`).
- PostgreSQL is started with `--pull never` after image preflight (`:622-630`, `:864-879`); the integration container is run with `--rm --no-deps` (`:885-889`).
- Cleanup uses exact-project `docker compose down --volumes`, then reinspects resources; it retains run metadata unless cleanup is verified (`:688-790`, `:901-949`). This is appropriately scoped to the generated project, not the protected local Docker resources.
- The runner handles SIGINT/SIGTERM and gives child processes bounded termination/close grace periods (`:219-384`, `:1279-1305`). The CI job has a 30-minute timeout (`ci.yml:32-34`), while individual runner stages have shorter bounded timeouts (`run-isolated-tests.mjs:38-49`). The runner attempts cleanup on cancellation and reports uncertain cleanup rather than claiming success.
- **Limitation:** real cancellation behavior has not been exercised on GitHub Actions. A hard platform cancellation or runner teardown can interrupt cleanup; the ephemeral VM should be discarded afterward, but successful Compose cleanup cannot be claimed without a verified runner result. Diagnostic metadata is local to the hosted VM and is not uploaded by the current workflow.

### Docker build, dependency behavior, and provenance

- PostgreSQL is digest-pinned in both workflow and Compose (`ci.yml:45`; `compose.phase2-test.yaml:3`).
- The integration Dockerfile uses `FROM node:20.20.2-bookworm-slim` without a digest (`Dockerfile.integration-test:1`). A tag alone does not provide immutable base-image identity.
- The build command applies `org.amir-chat.b0.integration=approved` (`ci.yml:46`), and the Dockerfile repeats that label (`Dockerfile.integration-test:2`). The runner checks the label’s value (`run-isolated-tests.mjs:635-651`) but does not verify a source revision, Dockerfile/lockfile hash, base digest, final digest, signature, or provenance attestation. The label is not independent proof of image origin.
- `.dockerignore:1-23` excludes `.git`, `.npmrc`, `.env`/`.env.*`, local dependency/build output, and local database data from `COPY . .`. `.gitignore` protects many similar local artifacts but does **not** ignore `.npmrc` (see §8).
- The integration job runs `pnpm install --frozen-lockfile` on the host (`ci.yml:44`) and the Dockerfile separately runs a filtered frozen install (`Dockerfile.integration-test:10-11`). The runner itself uses Node built-ins on the host and executes migration/tests inside the image. The host install may be redundant and adds dependency-install time/network exposure; whether to remove it should be decided in a separately authorized workflow change.
- `actions/setup-node` enables pnpm caching (`ci.yml:21,43`). The package cache is hosted by the CI platform, and its retention/access behavior is subject to GitHub policy and repository settings; these were not checked.
- No artifact upload step exists. The runner removes its temporary Vitest JSON report after processing; the workflow relies on normal job logs for visible results. Run log retention and organization policy are **UNKNOWN**.

### B0 test and runner correctness

The CI job does invoke `pnpm --filter api test:integration` (`ci.yml:47-49`), which resolves to the API package script `node ./scripts/run-isolated-tests.mjs` (`apps/api/package.json:20-21`). This exercises the intended B0 orchestration rather than merely running the unit-test suite.

The runner’s local source checks establish that it:

1. Uses exactly `test/integration/test-database.identity.integration-spec.ts`, names exactly two expected cases, and requires exactly two passing tests, zero failures, and zero skipped/todo tests (`run-isolated-tests.mjs:30-37`, `:1128-1190`).
2. Verifies a unique run database, `b0_test_app` session identity, `b0_bootstrap` ownership, and that the app role lacks superuser, database/role creation, replication, and bypass-RLS privileges. It also checks no `PUBLIC CONNECT` and no connection to other databases (the integration spec and test helper).
3. Starts PostgreSQL before the integration container, runs `prisma migrate deploy` before Vitest, then verifies cleanup (`run-isolated-tests.mjs:864-889`, `:1232-1264`, `:688-790`).
4. Uses a PostgreSQL bootstrap role distinct from the restricted application role; initialization revokes `PUBLIC CONNECT` and creates the app role with restricted attributes (`init-test-role.sh:34-58`).
5. Uses random temporary credentials, protects the temporary file with restrictive permissions where supported, redacts the connection URL/password from captured child output, and checks host environment variables do not contain inherited database credentials (`run-isolated-tests.mjs:208-216`, `:409-438`, `:520-553`).

This is a strong **source-level correctness design**, not proof that the current image was built from the current source, or that B0 passes. No CI run, image build, migration, integration test, or cleanup was executed. B0 remains **NOT RUN**.

## 4. Private repository privacy assessment

**Private repository does not mean source code never leaves the owner’s control.**

If used, source and workflow files are stored by GitHub, checked out onto a GitHub-hosted runner, and processed by GitHub Actions services. Repository collaborators and organization administrators with appropriate access may access source and run metadata. GitHub-hosted runners and enabled caches/artifacts can process or retain data under the account’s configured policies.

The current workflow does not upload source publicly or configure a public artifact. It does use `actions/setup-node` caching. Job logs will contain command output and workflow metadata, and the runner prints a unique run ID, cleanup status, and results. The actual log retention period, cache access settings, repository collaborator list, organization policies, and private repository status are **UNKNOWN**.

Fork/pull-request considerations:

- A PR workflow runs code from the PR on the hosted runner.
- The declared token permission is read-only and no secrets are explicitly passed, which is preferable to a privileged token or `pull_request_target`.
- A read-only token is still a credential; checkout’s default credential persistence should be disabled unless required.
- Third-party action references and dependency installation form a supply-chain boundary. Mutable action tags should be replaced with reviewed immutable commit SHAs.
- Private source remains visible to authorized collaborators and the service provider; private hosting is not local-only execution.

Before approval, the owner must review repo visibility, collaborators, organization administrators/policies, runner/log/cache/artifact retention, and whether source processing by GitHub is acceptable.

## 5. Billing and quota

No account or billing information was accessed. The following are **UNKNOWN**:

- Whether an existing private repository exists and is the intended source.
- Whether GitHub Actions is enabled or restricted by organization policy.
- Included Actions minutes/usage allowance and remaining balance.
- Whether the required Ubuntu runner is included or billable under the owner’s current plan.
- Spending limit, billing alert, and overage configuration.
- Artifact/cache storage allowance, retention, and any storage charges.
- Whether repeated pushes/PRs could exceed the owner’s approved cost envelope.

The owner must manually verify these items before authorizing a workflow run. No current price, quota, free-tier guarantee, or plan recommendation is asserted.

## 6. Local repository readiness

- Filesystem inspection found **no `.git` directory** at the project path. Therefore there is no locally inspectable branch, remote configuration, tracked/untracked status, or commit history. No Git command was run and no remote was contacted. This does not establish whether an unrelated private repository exists elsewhere.
- A names-only inventory (contents were not opened) found:
  - `.env`
  - `.env.example`
  - `apps/api/.env`
- `.gitignore:8-10` ignores `.env` and `.env.*` while allowing `.env.example`. `.dockerignore:3-9` and `:2,5` also excludes environment files and npm configuration from Docker build context. These local environment files should not enter source control or the build context, but absence of `.git` means their tracked status cannot be checked.
- The workspace scan also found generated directories `apps/web/.next`, `apps/admin/.next`, `apps/mobile/.dart_tool`, `apps/mobile/build`, and `apps/api/dist`. Corresponding ignore patterns exist (`.gitignore:1-7,36-41`).
- No `.npmrc` or private-key/certificate/database-dump file was reported by the names-only scan outside skipped generated/vendor folders. The scan did not open any such content.
- `.gitignore` includes keys/certificates, database files/dumps, backups, logs, and common build output (`.gitignore:12-41`). It does **not** include `.npmrc`, even though `.dockerignore` does. Add an appropriate `.npmrc` ignore rule before any future repository initialization unless a safe, non-secret project `.npmrc` is intentionally versioned.
- The workflow checks out repository source and uses frozen dependency resolution; the runner creates its own temporary Compose environment file and credentials. No CI step is designed to consume local untracked `.env` files or generated build directories. A clean checkout is therefore the expected CI input; the local workspace’s untracked state cannot be compared because `.git` is absent.
- Root package metadata declares `packageManager: pnpm@9.15.9`; workflow uses pnpm 9.15.9 and Node 20.20.2. The Dockerfile uses the same Node version tag. `pnpm-lock.yaml` is format 9 and the workflow uses frozen installs. The package engines are lower bounds (`>=`), not exact pins; CI itself selects the stated versions.

## 7. Recommended future CI design

This is a proposal only; none of it was implemented.

1. Put the B0 gate in a separate narrowly scoped workflow with `workflow_dispatch` and an explicitly approved protected branch/environment. Avoid automatic B0 execution on every push or pull request. Keep general CI triggers separate if still needed.
2. Use GitHub-hosted ephemeral Linux only after private-source hosting and billing approval. Use no local runner and no self-hosted runner on the constrained Windows machine.
3. Set only `contents: read` at the B0 job level; set checkout `persist-credentials: false` unless a documented later Git operation needs the token. Do not pass repo secrets or long-lived credentials to the job.
4. Pin every `uses:` reference to a reviewed full commit SHA (with a comment naming the upstream release). Review action updates deliberately.
5. Pin the Node base image by digest where feasible; retain the existing PostgreSQL digest. Record commit/revision, Dockerfile and lockfile SHA-256, base and final image digests, runner/tool versions, and build result. Treat labels as descriptive only.
6. Preserve the runner’s unique project/database IDs, role split, exact test inventory/count checks, stage timeouts, redaction, and exact-project cleanup verification. Do not add access to protected local resources or weaken the database role.
7. Prefer serializing duplicate manual B0 runs or otherwise ensuring each uses independent run IDs. Do not cancel a running job merely to start a newer one if that could interrupt cleanup.
8. Upload no environment files, raw Vitest JSON, full Docker logs, or unreviewed output. If an artifact is necessary, generate a small sanitized report after cleanup verification and confirm retention/access policy first.
9. Keep a job timeout larger than the runner’s bounded stage sequence and report `CLEANUP_FAILED` / `CLEANUP_NOT_VERIFIED` as failure. Treat a canceled job as inconclusive unless cleanup status was emitted and verified.
10. Review whether the host `pnpm install` is necessary for the B0 job; remove redundant work only in a separately authorized change after confirming the runner needs.

## 8. Findings and required remediation (priority order)

| ID | Priority | Finding | Evidence | Required action before execution |
|---|---|---|---|---|
| F1 | HIGH | Broad automatic triggers can launch B0 on pushes and pull requests, including PR-controlled code, without a manual B0 gate. | `.github/workflows/ci.yml:3-5,32-49` | Separate B0 into an explicitly manual/protected workflow or add owner-approved gating and filters. |
| F2 | HIGH | Actions are referenced by mutable `@v4` tags; a tag update/compromise can change executed code. | `.github/workflows/ci.yml:14-18,36-42` | Review and pin each Action to an immutable full commit SHA. |
| F3 | MEDIUM | Checkout does not disable credential persistence. A read-only `GITHUB_TOKEN` may remain in local Git configuration and be readable by later job code. | `.github/workflows/ci.yml:7-8,14,36` | Set `persist-credentials: false` unless required; keep token read-only and do not use secrets. |
| F4 | MEDIUM | Node base is tag-pinned only; runner accepts an `approved` label rather than independently verifying image provenance. | `apps/api/Dockerfile.integration-test:1-2`; `apps/api/scripts/run-isolated-tests.mjs:635-651`; `.github/workflows/ci.yml:45-46` | Pin/record base digest and record source/lockfile/final-image digests or signed provenance. |
| F5 | MEDIUM | Private repo/Actions billing, policy, collaborator access, and retention are unknown; private hosting still transfers source to GitHub. | Account-level facts not locally inspectable; cache configured at `.github/workflows/ci.yml:21,43` | Owner manually verifies source-hosting approval, access controls, quotas, spending limits, and retention. |
| F6 | LOW | `.gitignore` does not exclude `.npmrc`; a future user-level registry config could be accidentally staged. No `.npmrc` was found in the inspected workspace scan. | `.gitignore:1-41` (no `.npmrc` rule); `.dockerignore:2,5` | Ignore `.npmrc` unless intentionally maintaining a reviewed, credential-free project file. |
| F7 | LOW | Host `pnpm install` appears redundant for the B0 job and duplicates dependency installation in the image build, increasing time/network/cache exposure. | `.github/workflows/ci.yml:44-47`; `apps/api/Dockerfile.integration-test:10-13`; `apps/api/package.json:20-21` | Review and simplify in a separately authorized workflow change; not required to claim current test logic incorrect. |
| F8 | NOT VERIFIED | Cancellation and cleanup have not been tested on the actual hosted runner. The code attempts bounded cleanup and retains metadata on uncertainty, but no successful CI evidence exists. | `apps/api/scripts/run-isolated-tests.mjs:688-790,901-949,1279-1305`; no CI run | Require a separately authorized first run and inspect cleanup result; no B0 completion claim before passing evidence. |

## 9. Exact prerequisites and approvals for a future execution task

1. Owner confirms an **existing private repository** (no repository creation/publication in this task), approves GitHub as a source processor, and reviews collaborators/organization access.
2. Owner manually confirms Actions policy, runner availability, remaining allowance, spending caps, log/cache/artifact retention, and any expected charges. Record the approved budget.
3. Owner approves a separate workflow change for manual gating, immutable Action SHAs, checkout token persistence setting, and image provenance controls. No such change is authorized by Task24.
4. Owner authorizes source publication to the existing private repo and a specific B0 workflow run. The first push must not happen implicitly as part of this assessment.
5. Before execution, confirm the runner uses GitHub-hosted ephemeral Linux, least-privilege `contents: read`, no project secrets, and no self-hosted runner or local Docker context.
6. Record the commit SHA, workflow revision, lockfile/Dockerfile hashes, base/final image identity, and sanitized CI result.
7. Require exactly the expected two B0 integration tests to pass, including database identity, role privileges, migrations, and cleanup verification. Any timeout, cancellation, missing result, or uncertain cleanup is **NOT VERIFIED**, not success.
8. Keep artifacts limited to reviewed sanitized output; verify retention and access controls before upload.

## 10. Actions not performed

**PASS — no prohibited operation occurred.** No repository was created or modified; no account or billing page was accessed; no Git command, remote access, network request, source upload, workflow dispatch, CI run, secret access, Docker operation, database connection, migration, test, cleanup, configuration change, or project modification occurred. Environment files were identified by filename only; their contents were not read. No protected Docker resource was touched.

**Overall Task24 status: PASS WITH LIMITATIONS (assessment complete).**  
**Future GitHub Actions execution readiness: BLOCKED pending F1–F5 and owner approvals.**  
**B0 status: BLOCKED / NOT RUN.**
