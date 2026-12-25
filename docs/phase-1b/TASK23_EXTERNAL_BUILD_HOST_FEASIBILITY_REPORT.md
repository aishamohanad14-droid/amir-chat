# Task23 — External Build Host Feasibility Report

**Task date:** 2026-12-09  
**Mode:** Read-only investigation and planning  
**Assessment status:** PASS WITH LIMITATIONS  
**B0 execution status:** BLOCKED — no build, pull, runtime, migration, test, or cleanup was authorized or performed.

## 1. Executive summary

The current Windows/Docker host is not a suitable place to attempt the B0 image build or runtime gates now. The latest Task22M snapshot showed about **1.2 GiB available physical RAM**, **27.32 GiB free on C:**, and Docker configured with **4 CPUs / approximately 3.76 GiB memory**. The pinned PostgreSQL image and existing container baseline are available, but the pinned Node base image was not present locally at the time of Task22M. The prior `pnpm install` timeout is known from the task history, but no build telemetry establishes its cause or actual peak memory/disk requirements.

The least-risk path depends on owner-controlled facts that remain unknown:

1. If an existing **private GitHub repository** already contains this workflow, repository privacy is acceptable, and Actions usage/cost is approved, the existing ephemeral Ubuntu-hosted CI job is likely the lowest setup-cost candidate. Its current limits and the account’s billing/quota are **NOT VERIFIED**; using it transfers source to GitHub.
2. If external source hosting is not acceptable, use an owner-confirmed **spare Linux computer** dedicated to this test. Whether one exists is **UNKNOWN**.
3. Do not use a local VM on the current Windows host: it would still compete for the same constrained physical RAM and C: backing disk.
4. Do not choose an unverified cloud free tier based on advertised labels alone. Provider limits, cost, data handling, and Docker support were not checked online and remain **UNKNOWN**.

An isolated host can build and run the test sequentially without touching the current protected Docker resources, but actual B0 stage peaks remain **NOT VERIFIED**. The existing image’s `approved` label is not provenance. No source/lockfile attestation links the current image digest to the current source fingerprints.

## 2. Scope and inspected project evidence

Inspected locally without modifying files:

- `apps/api/Dockerfile.integration-test`
- `infrastructure/docker/compose.phase2-test.yaml`
- `infrastructure/docker/test-db/init-test-role.sh`
- `apps/api/scripts/run-isolated-tests.mjs`
- `apps/api/package.json`, root `package.json`, `pnpm-workspace.yaml`, and `pnpm-lock.yaml`
- `apps/api/test/integration/test-database.identity.integration-spec.ts`
- `.dockerignore`
- `.github/workflows/ci.yml`
- Prior Task21B, Task22, and Task22A reports

The project’s Dockerfile uses `node:20.20.2-bookworm-slim` (tag, not digest), installs OpenSSL, copies the filtered workspace, performs `pnpm install --filter api... --frozen-lockfile`, then runs Prisma generation. The root package specifies pnpm 9.15.9; the workflow also selects Node 20.20.2 and pnpm 9.15.9. The lockfile uses format 9. `.dockerignore` excludes environment files, `.npmrc`, `node_modules`, build outputs, and local database data. The build-context byte size was not measured.

Compose defines only `postgres` and `integration`. It uses PostgreSQL 16.6 pinned by digest, a project-scoped `pgdata` volume, an internal network, and a health check. The runner starts the exact project’s PostgreSQL service, verifies database identity/role privileges, runs migrations, then invokes Vitest, and finally performs exact-project cleanup and resource reinspection. The expected integration inventory is one file with exactly two passing tests.

The existing workflow in `.github/workflows/ci.yml` has `push` and `pull_request` triggers and an `api-postgres-integration` job on `ubuntu-latest`. It checks out the repository, installs Node/pnpm dependencies, pulls the pinned PostgreSQL image, builds `amir-chat-b0-integration:ci`, and runs `pnpm --filter api test:integration`. The workflow was inspected only; it was not run. It requires source to be available to GitHub Actions and does not provide a manually isolated execution path without an authorized repository event or a future workflow change.

## 3. Options comparison

| Option | Availability / resource fit | Initial and recurring cost | Privacy / source exposure | Complexity and reliability | Assessment |
|---|---|---|---|---|---|
| Existing spare Linux computer | Existence **UNKNOWN**. Could isolate Docker from Windows; capacity must be measured and suitable Docker/Compose installed. | If already owned, no acquisition cost; electricity/maintenance **UNKNOWN**. | Best control if kept owner-managed and source is transferred only with approval. | Moderate setup; reliability depends on hardware and network. | Preferred if available and adequately resourced, especially if source must stay outside hosted CI. |
| Local Linux VM on current Windows host | Shares the same 7.88 GiB physical RAM and C: backing disk. Dedicated VM would not create additional capacity; nested virtualization may add complexity. | No cloud charge, but host resource and storage cost; actual overhead **UNKNOWN**. | Local, but VM disk can still consume C:. | High contention risk; current host has only ~1.2 GiB available RAM. | **NOT RECOMMENDED** for B0 on the current machine. Do not create/start a VM in this task. |
| Free/low-cost cloud VM | Provider-specific Docker support, RAM/disk quotas, outbound network, and idle/ephemeral behavior not researched online. | **UNKNOWN**; free-tier status does not guarantee no charges. | Requires source transfer to provider and credential/data-policy review. | Variable; risk of quota exhaustion, account limits, or unexpected billing. | **UNKNOWN** until provider limits, price, and terms are verified and approved. |
| Existing hosted GitHub Actions workflow | Workflow already targets `ubuntu-latest`; actual runner capacity and account quota are not verified. | Incremental cost may be zero if covered by an existing allowance; billing/usage **UNKNOWN**. | Source is provided to GitHub; private repository and owner approval required. No public publication is necessary if an existing private repo is used. | Lowest setup if private repo and Actions are already enabled; job is ephemeral and isolated from local Docker. | Potentially lowest setup-cost route if private-source hosting and usage terms are acceptable. |
| Self-hosted CI runner | Could run on a spare computer, not the current constrained host. | Hardware/operations cost **UNKNOWN**. | Source remains on owner-controlled host, but CI credentials and runner hardening are required. | More setup and long-lived credential/runner attack-surface risk. | Consider only with an isolated, disposable or tightly managed host and separately approved registration/configuration. |

No provider limits, prices, subscription terms, account state, repository existence, or Actions quota were verified. No cloud provider or account was contacted.

## 4. Resource estimates by stage

**Evidence limitation:** actual peak RAM and disk were not recorded for any B0 build, startup, migration, test, or cleanup stage. The previous `pnpm install` timeout is not proof of OOM or disk exhaustion. The following are planning assessments, not product requirements or guaranteed minimums.

| Stage | RAM | CPU | Disk | Network | Sequential? | Evidence and confidence |
|---|---|---|---|---|---|---|
| Docker image build / pnpm install | Actual peak **UNKNOWN**. The current daemon is configured for ~3.76 GiB and the prior install timed out; neither establishes a valid minimum. | Buildx/daemon currently reports 4 CPUs. A 4-vCPU host is a reasonable planning target, not a measured minimum. | Actual peak **UNKNOWN**. Current B0 image inspect reports 314,073,489 bytes, while history includes an 800 MB layer; global Docker image usage is 1.962 GB and cache 2.202 GB. Build context, download cache, intermediate-layer peak, and VHDX growth are unmeasured. | Needs Debian package access (`apt-get`), package-registry access for pnpm dependencies, and likely Docker registry access for the Node base unless preloaded. | Yes; Dockerfile instructions execute in order. Runtime should not overlap the build. | Prior timeout and Dockerfile indicate resource-sensitive install; peak requirements **UNKNOWN / LOW confidence**. |
| Prisma generation | Actual peak **UNKNOWN**. | Runs after package installation; CPU demand not measured. | Generated client adds image files; size not measured separately. | Usually uses installed packages/schema; exact network behavior not measured. | Yes; a separate Dockerfile step after install. | Dockerfile confirms order only; **LOW confidence** for resource estimate. |
| PostgreSQL startup / bootstrap | Current unrelated protected PostgreSQL containers observed around 25–31 MiB each at one `docker stats` snapshot. This is not a cold B0 startup peak. | No per-stage CPU sample exists. | Fresh project-scoped test volume; size after initialization/migrations **UNKNOWN**. | Internal Compose network only at runtime; PostgreSQL image must already exist because runner preflight requires it and Compose uses `--pull never`. | Yes; runner starts and waits for PostgreSQL before integration. | Baseline counters are contextual evidence only; **LOW confidence** for B0 peak. |
| Identity / privilege verification | Actual peak **UNKNOWN**; query is bounded and returns identity/privilege metadata. | No per-stage CPU measurement. | Negligible report/result size is expected, but not measured. | Internal connection to the isolated PostgreSQL service. | Yes; before migration. | Runner sets connection timeout 5s and query timeout 10s; no runtime measurement. **LOW confidence**. |
| Migrations | Actual peak **UNKNOWN**; depends on migration count, schema operations, and engine state. | No measured migration CPU. | Migration-generated database files are **UNKNOWN**; the disposable volume bounds their ownership, not size. | Internal DB connection; no external service expected by the runner. | Yes; completes before Vitest. | 120s process timeout; no migration run in this evidence. **UNKNOWN**. |
| Vitest integration | Actual peak **UNKNOWN**. Exactly two expected test cases in one file; tests verify identity and grants against the run database. | No test CPU measurements. | Test report is written in a temporary directory; size not measured. | Internal PostgreSQL connection. | Yes; follows migrations; PostgreSQL remains running during tests. | Test inventory is directly inspected, but no integration execution occurred. **LOW confidence**. |
| Cleanup / post-cleanup verification | Expected to be small relative to build/runtime, but no measured peak. | Low activity is plausible; no measurement. | Removes only exact run project’s resources, including disposable `pgdata`, after ownership validation. Build cache/image are not removed by runner. | Docker daemon API only. | Last stage; inspect before and after cleanup. | 30s cleanup timeout and 10s resource-inspection timeout; real runtime cleanup behavior remains untested. **LOW confidence**. |

Earlier reports proposed **3 GiB host-available RAM sustained for 10 minutes, 4 GiB Docker memory, 30 GiB host free disk, and 20 GiB Docker VM free disk** as conservative screening values. These are **not official requirements and not measured B0 peaks**. Task22M’s host sample (1.2 GiB RAM and 27.32 GiB C: free) fell below those screening values. The VM’s ~950.5 GiB free is guest filesystem capacity and does not guarantee that its dynamically backed VHDX can grow on C:.

**Practical planning envelope, not a minimum:** select a host that can sustain the above screening values while idle Docker and the OS are running; prefer additional margin rather than sizing exactly to them. For planning, 4 vCPUs and at least 4 GiB available to the Docker workload are sensible starting assumptions, but no evidence proves that they are sufficient. Record phase-level RAM and disk peaks on an isolated host before considering the current Windows host.

## 5. Image provenance and reproducibility plan

Task22M inspected the existing `amir-chat-b0-integration:ci` image:

- Image ID and repository digest: `sha256:7600b5af467389e09aa539a6eb20347c7eac26ebf69f990e36b901f69434c9b5`
- Created `2026-12-06T22:34:22.811145552Z`, Linux/amd64
- The inspected label was `org.amir-chat.b0.integration=approved`; that label is not provenance.
- No source revision, Dockerfile/lockfile fingerprint, base-image digest label, or independently verified attestation was available in inspected metadata.
- Current Dockerfile SHA-256: `A087E3859EA0219EAC33B1C7E28FFD8840F172581623585DC00B0309393CE1D6`
- Current `pnpm-lock.yaml` SHA-256: `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`
- The Node base tag was not present locally in Task22M; no pull was attempted.

The existing image cannot be tied to the current source/lockfile based on its digest or approval label alone. A trusted external provenance record could theoretically establish that link, but none was found in the evidence reviewed. No network lookup was authorized.

For a future separately authorized build:

1. Preserve exact Dockerfile, lockfile, workspace manifests, and a source revision identifier; record SHA-256 fingerprints before building.
2. Resolve and pin `node:20.20.2-bookworm-slim` to an immutable digest where feasible. This requires an authorized Dockerfile change if the current tag is replaced by a digest. Record the pinned PostgreSQL digest already present in Compose.
3. Record OS/architecture, Docker Engine/Compose/BuildKit versions, CPU/RAM/disk available at start, builder settings, build command, and timestamps.
4. Build on a clean isolated host with frozen dependencies. Use a unique build tag there; do not overwrite or trust the existing unverified local tag.
5. Record final image ID/digest, image metadata, source/lockfile/base digests, and a signed provenance/attestation or SBOM if available. The `approved` label must not substitute for this evidence.
6. Prefer running the B0 integration sequence on the same isolated host and returning only the signed report/provenance, avoiding image transfer entirely.
7. If image transfer is needed, transfer only the image (never Docker volumes) through an owner-approved encrypted channel. Verify a cryptographic checksum and the image manifest digest at the receiver. An archive checksum protects transfer integrity but does not, by itself, prove source provenance.
8. The Compose file hardcodes `amir-chat-b0-integration:ci`; using a unique tag in a later run would require a separately authorized config change or a deliberate tag operation on the isolated host. Do not overwrite the current Windows tag without explicit authorization.

## 6. Security and isolation requirements

- Use a dedicated, single-purpose host or ephemeral hosted runner, separate Docker daemon/context, and a unique Compose project ID. Never connect it to the current Docker daemon or use the protected containers, networks, or volumes.
- Keep the Compose network internal. Use only its project-scoped ephemeral PostgreSQL volume; do not mount, copy, back up, or move existing AMIR CHAT data.
- Preserve `b0_bootstrap` and `b0_test_app` separation. The application role remains restricted; do not grant superuser, database creation, role creation, replication, bypass-RLS, broad `PUBLIC CONNECT`, or access to other databases to make tests pass.
- Generate short-lived random credentials on the isolated host. Keep them out of source, build args, command output, artifacts, and logs. Protect the temporary environment file using restrictive filesystem ACLs. The current runner redacts database URLs and retains metadata/configuration when cleanup cannot be verified.
- Restrict source and logs to approved people and storage. Do not upload source to a cloud/CI provider unless the owner explicitly approves the provider, repository privacy, retention, access controls, and billing.
- Keep test reports and build logs free of credentials. Review redaction behavior before retaining artifacts; avoid printing environment variables or connection URLs.
- Preserve exact-project ownership checks and inspect resources before and after cleanup. If cleanup is `CLEANUP_FAILED` or `CLEANUP_NOT_VERIFIED`, do not claim success or delete retained diagnostic metadata automatically; require a separately authorized recovery review.

## 7. Cost and privacy assessment

| Option | Cost status | Privacy | Recommendation |
|---|---|---|---|
| Existing spare computer | Acquisition cost may be zero if already owned; availability and operating cost **UNKNOWN**. | Highest owner control if no external source transfer is used. | Good low-cost choice if the owner confirms the machine exists and it meets measured headroom. |
| Local VM on current Windows host | No cloud fee; actual hardware/energy cost is not assessed. | Stays local. | Not suitable now: VM competes for the same limited RAM and C: disk. |
| Free/low-cost cloud VM | Price, quotas, idle behavior, storage charges, and Docker support **UNKNOWN**; not checked online. | Requires source/project transfer to the provider. | Do not select until current limits, terms, privacy, and billing are verified and approved. |
| Existing hosted GitHub Actions job | Account plan, included minutes, and any charge **UNKNOWN**. | Source is transferred to GitHub; private repo avoids public publication but remains external hosting. | Potentially cheapest setup if existing private repo/Actions is approved; no repo/account state was checked. |
| Self-hosted CI | Hardware and maintenance cost depend on an available spare host; **UNKNOWN**. | Can keep source local, but runner credentials and registration increase security responsibilities. | Use only on an isolated spare host, not the current constrained Windows machine. |

No purchase, trial, subscription, cloud account, repository, or CI runner was created.

## 8. Risks and unresolved questions

- **UNKNOWN:** whether an adequately resourced spare computer exists.
- **UNKNOWN:** whether the project already has a private GitHub repository, Actions enabled, adequate quota, or approved billing. No GitHub/account interaction occurred.
- **UNKNOWN:** current provider-specific free-tier limits, prices, retention, and Docker support; no external network research was permitted.
- **NOT VERIFIED:** actual peak RAM and disk for build, fresh PostgreSQL startup, migrations, tests, and cleanup. The earlier pnpm timeout has no retained peak telemetry in the inspected reports.
- **NOT VERIFIED:** Docker VHDX maximum/physical allocation and exact space available for future growth on C:.
- **NOT VERIFIED:** existing image source/build provenance. Current image size metadata (314,073,489 bytes) and an 800 MB history layer are inconsistent as simple size indicators; neither establishes transient build peak.
- **Risk:** current CI workflow runs on push and pull request. If connected to a repository, that trigger may execute automatically; use only with explicit source-sharing and CI authorization.
- **Risk:** mutable Node base tag undermines long-term reproducibility until its digest is pinned or its resolved digest is captured and attested.

## 9. Recommended approach and future prerequisites

**Recommended decision sequence:**

1. Ask the owner whether source may be hosted by GitHub Actions in an existing private repository and whether current Actions billing/quota has been verified. If yes, the existing ephemeral Ubuntu workflow is the lowest-setup-cost candidate, subject to resource and provenance review.
2. If external source hosting is not approved, ask whether an owner-controlled spare Linux computer is available. If so, use it as an isolated build-and-test host; this is the preferred privacy-preserving path.
3. If neither exists, pause and compare cloud options only after current prices, quotas, privacy terms, Docker support, and data retention are independently verified. Do not use the current local VM as a workaround.

Before any future execution task, require:

- Explicit authorization naming the selected host, permitted network access, build/pull, runtime, migration/test, cleanup, and any source/image transfer.
- A measured preflight on that host covering sustained available RAM, daemon memory/CPU, host free disk, Docker VM/data-disk free space, and Docker/Compose/BuildKit versions.
- An immutable Node base digest or an explicitly approved Dockerfile pinning change; locked pnpm install and source/lockfile fingerprints.
- A documented source privacy, credentials, log retention, and billing decision.
- A fresh protected-resource baseline on the current Windows Docker host if any operation will touch that daemon. Prefer not to use it at all.
- A unique isolated project/database/volume, existing restricted-role acceptance criteria, bounded stage execution, and exact cleanup verification.
- An explicit stop/retention procedure for timeout, failure, cancellation, or uncertain cleanup.

## 10. Actions not performed

**PASS — no prohibited operation was performed.** This report was created from local file/configuration inspection and previously recorded read-only measurements. No Docker build, pull, run, load, export, Compose, SQL/DB connection, migration, test, cleanup, VM creation/start, cloud account/resource action, Git/CI operation, source transfer, purchase, process/service termination, configuration change, cache cleanup, or protected-resource modification occurred.

**Final assessment: PASS WITH LIMITATIONS. B0 remains BLOCKED and incomplete.**
