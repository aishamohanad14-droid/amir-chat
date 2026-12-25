# AMIR CHAT — Backend Phase 1B / B0 Implementation Plan

**Mode:** Read-only implementation planning  
**Phase 1A:** Closed  
**B0 objective:** Build test and security foundations only; do not implement auth or product features  
**Prepared:** 2026-12-06

## 1. Recommendation

**Recommendation: READY FOR OWNER REVIEW; B0 IMPLEMENTATION REQUIRES EXPLICIT
APPROVAL. Integration-test execution is not currently safe or operationally
verified.**

The current test guard does not require `NODE_ENV=test`, a test database URL,
or a unique database identity. The API can load `.env` after the test setup
guard has checked process variables, and Redis falls back to localhost. The
test Compose file is a database container definition, not an operational test
harness: it has a persistent fixed volume, no host port, no Redis, no test
runner, and does not provide an API `DATABASE_URL`. The development Compose
file publishes PostgreSQL and Redis on local ports 5432 and 6379.

The recommended B0 approach is to keep unit and mocked E2E suites service-free,
then run real integration tests only in a unique, disposable Compose project
with a private network, restricted test database role, explicit test identity,
and validated cleanup. This is a proposed design. No service status, test
database, or Compose operation was verified or performed.

## 2. Current Repository Findings

### PostgreSQL test Compose

`infrastructure/docker/compose.phase2-test.yaml` currently:

- Defines only PostgreSQL 16.6 pinned by image digest.
- Requires `PHASE2_TEST_DB_NAME`, `PHASE2_TEST_DB_USER`, and
  `PHASE2_TEST_DB_PASSWORD` for container initialization.
- Uses the same `PHASE2_TEST_DB_USER` as the image's `POSTGRES_USER`
  initialization identity; the configuration does not define a separate
  restricted application/test login.
- Attaches PostgreSQL to an `internal: true` network and publishes no port.
  A test process on the host cannot use this service directly as written.
- Sets `restart: unless-stopped`.
- Uses a fixed named volume `amir-chat-phase2-test_pgdata`; data can persist
  between runs.
- Has no Redis service, application test runner, migration/bootstrap script,
  generated URL, or cleanup orchestration.

This file is configuration only. It has not been started, and database health,
role privileges, image availability, networking, and teardown have not been
verified.

### Development services and environment selection

- `infrastructure/docker/compose.yaml` publishes its PostgreSQL and Redis
  ports on local host ports 5432 and 6379. A host allowlist that permits
  `localhost` alone therefore does not distinguish the test containers from
  development services.
- `apps/api/src/app.module.ts` calls `ConfigModule.forRoot` with
  `envFilePath: '.env'` and `validateEnvironment`. A real root `.env` file is
  present; its contents were **not** read.
- `apps/api/src/config/environment.validation.ts` defaults missing
  `NODE_ENV` to `development`; it validates PostgreSQL/Redis URL protocols,
  but does not validate test host, port, database name, user, or server
  identity. Development and test may omit the URLs.
- `apps/api/src/database/prisma.service.ts` reads `process.env.DATABASE_URL`
  directly.
- `apps/api/prisma.config.ts` reads the generic `DATABASE_URL` for Prisma CLI
  operations; there is no distinct test URL selector.
- `apps/api/src/database/redis.service.ts` uses
  `process.env.REDIS_URL ?? 'redis://localhost:6379'`. Missing configuration
  can therefore select the local development Redis service.
- `apps/api/test/test-safety.setup.ts` rejects `NODE_ENV=production` and
  rejects non-local hosts only when `DATABASE_URL` or `REDIS_URL` is already
  present. It accepts both URLs being absent. It does not check the port,
  database name, database role, Redis identity, or server identity.
- The test setup runs through Vitest `setupFiles`; `AppModule` may load
  `.env` later. The current guard does not validate values loaded from that
  file. The two E2E spec files assign `NODE_ENV='test'` in the spec module;
  that is not an explicit precondition enforced by the earlier setup guard.
- `prisma.config.ts` and Prisma service behavior make a generic
  `DATABASE_URL` a potential target for future integration/migration tests.
  A local host check cannot distinguish a dedicated test database from the
  development PostgreSQL service, nor from a local forward to another
  environment.

### Current test configurations and mocks

- `apps/api/vitest.config.ts` runs `**/*.spec.ts` and loads
  `test/test-safety.setup.ts`.
- `apps/api/vitest.config.e2e.ts` runs `**/*.e2e-spec.ts` and loads the same
  setup.
- `apps/api/test/app.e2e-spec.ts` overrides `PrismaService` and
  `RedisService` with mocks.
- `apps/api/test/openapi.contract.e2e-spec.ts` also overrides both providers.
- `apps/api/src/app.controller.spec.ts` provides mock Prisma and Redis
  providers.
- `apps/api/src/app.service.spec.ts` passes hand-written Prisma/Redis fakes,
  including deferred promises, directly to `AppService`.
- Other current unit specs are pure config, CORS, error-filter, or
  correlation-ID tests. No current PostgreSQL/Redis integration test was found.
- `.github/workflows/ci.yml` runs on `windows-latest`, installs dependencies,
  and runs `pnpm --filter api test`, Web build, and Admin build. It does not
  explicitly set `NODE_ENV=test`, run API E2E, start the isolated test
  Compose file, or run database integration tests.

### Flutter test foundation

- `apps/mobile/lib/core/data/dio_client.dart` constructs a basic Dio client
  with base URL and 15/30-second timeouts. It has no repository, interceptors,
  typed API result, or auth refresh integration.
- `apps/mobile/test/widget_test.dart` tests local preview search, local moment
  reactions, and preview-only wallet/gift actions. It does not exercise Dio,
  network success/error, authentication, or no-fake-fallback behavior.
- `apps/mobile/pubspec.yaml` already includes Dio, Riverpod, and
  `flutter_test`; no network-mocking dependency is currently declared.
- The prior real-data audit found that runtime screens consume local demo
  content. B0 must not delete or replace that content; future API-backed
  feature work must prevent it from being used as an error fallback.

## 3. Test-Isolation Threat Analysis

| Threat | Current exposure | Required B0 control |
|---|---|---|
| Test URL absent, accidental fallback | Test guard accepts missing database/Redis URLs; Redis service defaults to localhost | Test mode must have explicit connection mode; no implicit URL fallback. Unit/mocked E2E require no service URLs; integration requires dedicated test URLs. |
| Development DB mistaken for test DB | Both may be on `localhost`; development Compose publishes 5432; current guard checks host only | Require unique database name, dedicated least-privilege role, exact port/approved host or internal test-network alias, and post-connect server identity check before any write. |
| Production DB via env or local tunnel | `.env` may load after guard; a tunnel may present a localhost hostname | Test must not load `.env`; require exact test identity and role; reject unknown URLs before opening a socket; use an isolated network and credentials without production grants. |
| Test suite runs under wrong Node mode | Current guard only blocks production; CI does not explicitly set test mode | Require exact `NODE_ENV=test` before test setup/imports. Never rewrite production to test or silently default missing mode. |
| Prisma CLI targets generic URL | `prisma.config.ts` reads `DATABASE_URL` | In test mode require `TEST_DATABASE_URL` only; no generic `DATABASE_URL` fallback. Verify resolved DB identity before Prisma migration commands. |
| Redis connects to developer service | `RedisService` defaults to `localhost:6379`; development Compose publishes that port | Remove test-mode default; mock Redis unless the dedicated Redis integration profile is explicitly enabled with a validated test URL. |
| Stale test data contaminates runs | Current Compose volume has a fixed name and persists | Unique run-scoped Compose project and volume; cleanup only that exact project; no global prune or wildcard deletion. |
| Test role can alter other databases | Current Compose initializes `POSTGRES_USER` from the test DB user variable; privilege scope is not established by this file | Separate bootstrap identity from test application role; test role has access only to the uniquely named test DB and is not superuser/createdb. |
| Host-side tests cannot reach isolated service | Test Compose publishes no port and has no runner service | Recommended: run integration tests in a container on the private test network. Do not publish DB/Redis ports. |
| Wrong host alias accepted | General local-host rules are insufficient for container DNS | Only allow the `postgres`/`redis` service aliases from the dedicated integration runner on its unique internal network; alternatively, a separately approved host-run mode must use loopback-only ports and exact run identity. |
| Test cleanup damages non-test data | Generic destructive cleanup or a mistaken URL can affect a developer/shared DB | Validate parsed URL and connected database/user before migrations, truncation, or cleanup; use per-run database/project; restricted DB role; exact-resource cleanup. |
| Secrets appear in logs/build context | `.env` exists; proposed test runner would need build context and ephemeral credentials | Exclude `.env*`, credentials, and local artifacts in `.dockerignore`; do not log URLs/passwords; generate only short-lived test credentials during an explicitly approved run and remove them afterward. |
| Integration tests silently skip | CI currently has no integration job | Required integration job must fail when Docker, DB, or test identity is unavailable; no skip or fallback to mocks while reporting integration success. |

## 4. Required B0 Tasks in Dependency Order

### B0.1 — Freeze the test execution modes

Define separate modes before changing infrastructure:

1. **Unit and mocked E2E:** exact `NODE_ENV=test`; no test database or Redis
   URL is needed; database and Redis providers must be overridden/faked.
   If a generic `DATABASE_URL` or `REDIS_URL` is inherited, fail rather than
   use it.
2. **PostgreSQL integration:** exact `NODE_ENV=test`, explicit
   `TEST_DATABASE_URL`, test-run ID, database name, test role, and approved
   target mode. No generic `DATABASE_URL` fallback.
3. **Redis integration:** separate explicit opt-in with a dedicated
   `TEST_REDIS_URL` and test-run ID. It is not required for PostgreSQL-only
   tests.
4. Test setup and test runner must validate the mode before importing
   `AppModule`, constructing Prisma/Redis providers, running Prisma CLI, or
   performing cleanup.

### B0.2 — Prevent environment-file and default-client leakage

- Require `NODE_ENV` to be exactly `test` in every API test setup and CI test
  job. Missing and any other value fail before app/test imports.
- Disable `.env` loading in the test-mode `ConfigModule` path. The current
  workstation `.env` must not supply values to tests.
- Make Prisma service and Prisma CLI select `TEST_DATABASE_URL` only in test
  mode, and fail if it is missing when a real DB provider is requested.
- Make Redis service refuse a localhost default in test mode. Unit/E2E suites
  must continue to override it; Redis integration uses only
  `TEST_REDIS_URL`.
- Never print URL credentials, tokens, or the full test environment in guard
  errors.

### B0.3 — Harden the disposable test Compose project

- Keep the PostgreSQL image digest pinned.
- Replace the fixed named volume with a project-scoped disposable volume.
- Set test services to stop rather than restart automatically.
- Add a separate, restricted test DB login and a private initialization step;
  do not use the test application role as a cluster bootstrap/superuser.
- Add an isolated Redis service only for the explicit Redis-integration
  profile. No persistent Redis volume is needed for ephemeral throttling
  tests.
- Add an integration-test runner service attached only to the private
  `internal: true` network. Do not publish PostgreSQL or Redis ports to the
  host in the recommended mode.
- Use a unique validated Compose project name per run. Avoid a fixed volume
  name and never use global Docker cleanup.

### B0.4 — Add a guarded integration-test runner and DB identity preflight

Before any migration or destructive test setup:

1. Parse `TEST_DATABASE_URL`; require PostgreSQL scheme, expected internal
   host alias/network mode, port, exact run-specific DB name and dedicated
   test user.
2. Reject missing/ambiguous values, generic production/development names,
   inherited mismatched `DATABASE_URL`, and unsupported host/port combinations
   before opening a network connection.
3. Connect only from the isolated runner. Perform a read-only identity
   preflight and compare `current_database()` and `current_user` to the exact
   expected values. Check the test role is not superuser and cannot create
   or connect to non-test databases.
4. Do not run migration, truncate, delete, or fixture cleanup until every
   check passes.
5. Apply only the existing schema migrations to the disposable test DB for
   smoke validation. B0 creates no auth/product schema.
6. Clean only the unique run's test database/project/volume. Cleanup must
   refuse an empty ID, fixed/shared project name, or any target outside the
   approved prefix.

### B0.5 — Separate unit, E2E, and integration CI

- Keep unit and mocked E2E service-free.
- Set `NODE_ENV=test` explicitly for those commands.
- Add a separate Linux CI job for Docker-backed integration tests; current CI
  is Windows-only and has no Docker-backed test service.
- Run the integration job as a required check for changes that affect DB
  access/migrations/test guards. It must fail, not skip, if its service or
  identity is missing.
- Keep dependency install frozen to the existing lockfile; B0 must not
  update package dependencies or lockfile.
- Publish only bounded pass/fail and test counts. Never publish connection
  strings or test credentials.

### B0.6 — Establish Flutter HTTP test support without changing runtime data

- Keep the current Dio dependency; do not add a mocking package just for B0.
- Add a test-only Dio `HttpClientAdapter` or equivalent fake response
  boundary under the test tree. Feature repositories should receive a Dio
  instance so tests can inject the adapter without network access.
- Use Riverpod's existing async state facilities or a reviewed typed state
  contract for loading, success, empty, unauthorized, timeout, malformed
  response, and retry. Do not add a second custom state framework without need.
- Restrict demo fixture imports to explicit test scope in future
  feature-backed code. B0 does not delete or alter current runtime demo data.
- Once the first real endpoint is integrated, tests must prove that error,
  timeout, unauthorized, and malformed-response paths show an explicit error
  state and never render demo fixtures.

### B0.7 — Prepare auth test contracts, not auth implementation

Create and review test-case specifications for B1 before adding auth code.
Use fake email delivery, deterministic test-only keys, and fake clocks in
unit tests. Use isolated PostgreSQL for transaction and concurrency claims.
Do not create auth endpoints, tokens, users, roles, password hashes, or
migrations in B0.

### B0.8 — Pilot readiness package

Review the 20-person checklist in Section 12 with the security, operations,
privacy, and product owners. No invitation, account, email, or pilot
environment is created by B0 planning.

## 5. Exact Files Expected in a Future Approved B0 Implementation

These are proposed future changes only. They are not changed by this audit.

| Action | Exact path | B0 purpose |
|---|---|---|
| Modify | `apps/api/test/test-safety.setup.ts` | Enforce exact test mode, test-mode selection, URL policy, and fail-closed behavior before test modules load |
| Modify | `apps/api/src/app.module.ts` | Disable `.env` loading when and only when `NODE_ENV=test`; do not mask an invalid/missing test mode |
| Modify | `apps/api/src/database/prisma.service.ts` | In test mode require `TEST_DATABASE_URL`; never read generic/development URL for an integration provider |
| Modify | `apps/api/src/database/redis.service.ts` | Remove test-mode localhost fallback; require test URL for real Redis integration or use an explicit provider override |
| Modify | `apps/api/prisma.config.ts` | Select `TEST_DATABASE_URL` for test-mode Prisma CLI; preserve normal development/production URL selection outside tests |
| Modify | `apps/api/package.json` | Add separate guarded integration command; keep existing unit/E2E commands from silently becoming DB tests |
| Modify | `infrastructure/docker/compose.phase2-test.yaml` | Unique per-run project resources, restricted test role, internal runner/network, optional Redis test profile, no public service ports |
| Modify | `.github/workflows/ci.yml` | Explicit test environment for API tests and separate Linux Docker integration job |
| Create | `apps/api/test/test-environment.ts` | Pure, testable validation of mode, DB/Redis identity and allowed connection profile |
| Create | `apps/api/test/test-environment.spec.ts` | Table-driven guard tests for missing, mismatched, non-test and allowed configurations |
| Create | `apps/api/vitest.config.integration.ts` | Explicit integration-test selector, timeout and guarded setup |
| Create | `apps/api/test/integration/setup.ts` | Read-only database/user identity preflight before test setup/migrations |
| Create | `apps/api/test/integration/test-database.identity.integration-spec.ts` | Smoke tests asserting expected test DB identity and restricted role |
| Create | `apps/api/test/integration/test-database.ts` | Safe integration connection/fixture utilities scoped to verified test DB |
| Create | `apps/api/scripts/run-isolated-tests.mjs` | Cross-platform run-ID validation, test-mode preflight, Compose invocation, exact-project teardown and redacted output |
| Create | `apps/api/Dockerfile.integration-test` | Build a pinned API test runner from workspace files for the private Compose network |
| Create | `infrastructure/docker/test-db/init-test-role.sh` | Create the restricted per-test database role from ephemeral variables without committing credentials |
| Create | `.dockerignore` | Prevent root Docker build context from including `.env`, secrets, node_modules, build output, and local data |
| Create | `apps/mobile/test/support/fake_dio_adapter.dart` | Test-only Dio response/failure boundary; no production mock payloads |
| Later, with first endpoint | `apps/mobile/test/features/rooms/rooms_repository_test.dart` | Verify real room repository success/empty/error/timeout/malformed/retry behavior |
| Later, with first endpoint | `apps/mobile/test/features/rooms/rooms_page_test.dart` | Prove no demo room fixture is rendered on failed API states |
| Later, feature replacement | `apps/mobile/test/widget_test.dart` | Replace existing preview assertions as each feature becomes API-backed; do not preemptively delete current preview tests in B0 |

Existing `apps/api/vitest.config.ts` and
`apps/api/vitest.config.e2e.ts` should be reviewed and retain service-free
provider overrides. They need modification only if required to load the
strict guard before any test-module import. Do not create a database connection
from their shared setup file.

## 6. API Integration-Test Foundation

### Execution profiles

| Profile | Services | Required configuration | Pass condition |
|---|---|---|---|
| Unit | No real services | `NODE_ENV=test`; no `DATABASE_URL`/`REDIS_URL` inherited for tests that do not need them | All unit tests use fakes/mocks; zero socket/client connection attempts |
| Mocked E2E | No real services | `NODE_ENV=test`; explicit Prisma and Redis overrides | API contract runs with providers overridden; no Prisma query or Redis connect |
| PostgreSQL integration | One unique disposable PostgreSQL container | `NODE_ENV=test`, `TEST_DATABASE_URL`, run ID, expected database/user, isolated network | Preflight matches exact DB and role; migrations/tests touch only that DB |
| Redis integration | Unique disposable Redis container only when explicitly selected | `NODE_ENV=test`, explicit `TEST_REDIS_URL`, run ID and dedicated endpoint | Tests prove cross-client behavior and teardown only the test project |

### Lifecycle and cleanup

1. A runner validates the requested mode and unique run ID before Docker or
   database operations.
2. It creates a project-scoped Compose stack using an explicit temporary
   environment source, not the repository `.env`. Any generated test-only
   passwords exist only for that run, are not printed, and are not committed.
3. Unit/mocked tests run separately and do not require the stack.
4. Integration tests connect through the runner's private network. Host
   publication is unnecessary in the recommended mode. If an owner-approved
   host-run mode is later selected, bind only loopback, use an explicit
   run-specific port, and validate host + port + database + role.
5. The first DB operation is a read-only identity preflight. Unknown target,
   role, or database aborts before migrations or cleanup.
6. Use per-test transactions where compatible. For tests requiring concurrent
   independent transactions, isolate data by unique test-run/test IDs and
   restrict cleanup to tables/rows in the verified test database.
7. Teardown names the exact generated Compose project and volume. Never use
   `docker system prune`, a wildcard project/volume name, or a shared
   development DB cleanup command.
8. A failed cleanup is an explicit test-run failure and operator warning; do
   not report a green suite while containers/volumes are knowingly left
   behind.

### Database identity assertions

Before destructive setup, assert all of:

- `NODE_ENV === 'test'`.
- Integration mode is explicitly selected.
- URL scheme is PostgreSQL; no unsupported URL option/host.
- Database equals the unique run-specific test DB name; it is not `amir_chat`,
  `postgres`, a template DB, or a configured production/development name.
- User equals the dedicated test login; it is not the bootstrap user.
- Host/port match the selected isolated Compose profile (recommended internal
  `postgres:5432`) or separately approved loopback profile.
- A read-only server identity query reports the expected `current_database()`
  and `current_user`.
- The role is not superuser and has no access to any non-test database.
- Generic `DATABASE_URL`/`REDIS_URL`, when present, are rejected unless
  explicitly equal to the exact test target; they are never selected as a
  fallback.

## 7. Flutter API Testing Foundation

### State contract

Each future repository-backed feature must distinguish:

- **Loading:** no server data rendered yet; never populate with fixture data.
- **Success with data:** render only validated response objects.
- **Success empty:** render an empty state only after a successful empty
  response.
- **Unauthorized:** clear protected user data and route to the approved auth
  flow once implemented; never show previous or demo content.
- **Timeout/network/server failure:** explicit error and retry; no demo
  fallback.
- **Malformed response:** fail parsing/schema validation into an error state;
  never return success-shaped defaults.
- **Retry:** transition from error to loading; render new data only after
  success. If retry fails, remain error.

Use the existing Dio package with a test-only `HttpClientAdapter` or a
repository-injected Dio instance. Keep test fixtures under `apps/mobile/test/`.
Do not import `LocalDemoData` from production repositories/controllers.

### Measurable no-fallback tests

For the first integrated Rooms feature, the tests must:

1. Return a delayed successful response and prove loading contains no room
   sample names or fabricated listener counts.
2. Return an empty `200` and prove the empty state appears with no demo room.
3. Return `401`, `500`, timeout, and malformed JSON independently; each shows
   an explicit error/unauthorized state and none of the known demo sentinel
   records.
4. Fail once then succeed on retry; assert only the successful response's
   ID/title/count is displayed after retry.
5. Search source/runtime tests to ensure the production Rooms repository does
   not import `LocalDemoData`.
6. Assert buttons do not report join/follow/like/send success until a
   successful server response.

The existing preview-oriented
`apps/mobile/test/widget_test.dart` remains valid until a screen transitions.
Update its assertions only alongside replacement of that screen's local
behavior.

## 8. Authentication Test Readiness (No Auth Implementation in B0)

Prepare test requirements for B1. Use unit tests for deterministic policy and
mocked mail/key providers; use isolated PostgreSQL integration for persisted
state and races.

| Area | Required tests before the corresponding auth feature can ship |
|---|---|
| Registration validation | Required fields, strict DTO whitelist, canonical handle/email uniqueness, ambiguous identifier rejected, duplicate races yield one persisted identity |
| Email verification | No activation/session before verification; digest-only challenge; expiration, replay, invalid proof, resend limits; safe outbox failure |
| Login identifiers | Approved handle/email normalization; case/Unicode/IDN collision rules; generic credential errors; account enumeration resistance |
| Password policy | 15-character boundary under approved Unicode definition; 1024 UTF-8-byte maximum and one-byte-over rejection; no trim/normalization; no password/hash in logs |
| Compromised-password check | Local dataset hit rejected, non-hit accepted, dataset missing/corrupt behavior explicitly fails closed for registration/change |
| Session creation/revocation | DB-backed session creation; absolute and idle expiry; current-session logout, logout-all, revocation on password reset; another user's session cannot be revoked/read |
| Refresh rotation | Digest-only persistence, token rotates on use, old token replay handling, retry window semantics, concurrent refresh yields exactly one committed winner in real PostgreSQL |
| Unauthorized/expired state | Missing, malformed, wrong issuer/audience/signature, expired access token, revoked session, disabled/unverified user all denied |
| Rate limiting | Distributed counters across workers; identifier/IP keys are privacy-safe; Redis outage fails closed for required security controls; no silent local-only fallback |
| Security event logging | Success/failure/replay/rate-limit events recorded with safe metadata; password/token/OTP/recovery code/body absent; audit failure blocks sensitive success |
| Email safety | Fake outbox only in tests; identical public recovery response for known/unknown accounts; no email/token sent to real provider |

No auth tables, endpoints, credentials, test accounts, or auth tests are
implemented in B0. Test scenarios requiring transaction or concurrency
semantics are not considered proven by mocks alone.

## 9. B0 Test Cases and Pass/Fail Criteria

| Case | Pass criterion |
|---|---|
| `NODE_ENV` unset, `development`, `production`, or invalid | Test guard exits before test modules/providers are loaded; no socket/client attempt |
| `NODE_ENV=test`, unit/mocked E2E, no test URLs | Passes only if all DB/Redis dependencies are replaced; any real service construction fails closed |
| Integration flag set, `TEST_DATABASE_URL` missing | Immediate failure before Prisma/CLI/Docker data mutation |
| Generic dev/production URL supplied without exact test URL | Immediate failure; URL value/password is not echoed |
| URL with non-Postgres scheme, unapproved host/port, malformed path, or wrong DB name | Rejected before network connection |
| URL points to local dev DB on 5432 or 6379 | Rejected by required test DB/role/port identity, even though host is local |
| `.env` contains a value differing from test target | Test mode ignores `.env`; no URL is read from it or selected |
| Connected server reports wrong `current_database()` or `current_user` | Abort before migration, truncate, fixture setup, or cleanup |
| Test login is superuser or can access non-test DB | Preflight fails |
| Two simultaneous runs use different run IDs | They use distinct Compose projects, DBs/volumes and do not see each other's records |
| Missing Docker/DB/Redis in an integration job | Integration job fails explicitly; no skip or mock substitution |
| Cleanup has empty/invalid/shared project ID | Refuse cleanup and fail; never invoke global prune |
| Mocked API E2E | Provider invocation counters prove Prisma/Redis real clients were not used |
| Flutter API success/empty/failure/401/timeout/malformed/retry | Loading/empty/error/success states are distinct; no demo fixture renders after non-success |

## 10. B0 Security Acceptance Criteria

B0 is complete only when all are true:

1. API tests require exact `NODE_ENV=test` before test setup/module imports.
2. Test mode never loads `.env` and never falls through to development URL
   defaults.
3. Unit and mocked E2E tests run without PostgreSQL/Redis URLs and prove
   providers are overridden.
4. Integration mode requires an explicit test URL and unique run identity;
   URL/credential values are redacted from errors/logs.
5. The runner uses a dedicated restricted test DB role and verifies the
   connected DB/user before any write or cleanup.
6. The test target is an internal private test service or an explicitly
   approved loopback-only endpoint. No arbitrary/remote target is allowed.
7. Test Compose resources are unique, disposable, and only cleaned by exact
   run project identifiers.
8. PostgreSQL and Redis test data cannot reach development or production
   instances; unit/E2E do not connect to either service.
9. CI sets test mode explicitly and reports integration success only after
   real isolated integration tests pass.
10. Flutter test helpers are test-only, and feature tests fail if demo content
    appears in API error, unauthorized, empty, or malformed-response states.
11. No B1 authentication/product code or schema is introduced in B0.
12. Review confirms no test URL, password, key, email token, or real `.env`
    content is logged, committed, or copied into a Docker build context.

## 11. Explicit Exclusions

B0 does not implement registration, login, email verification, password
hashing/recovery, access/refresh tokens, sessions, MFA, RBAC, Admin bootstrap,
legacy claims, room/moment APIs, Flutter feature repositories, payments,
messaging, LiveKit, or any product feature.

B0 does not delete or replace Flutter demo data. It does not execute SQL or
migrations, change data, connect to services, start Docker, install/update
dependencies, or modify environment files/secrets. It sends no email and
contacts no pilot participant.

## 12. Future Controlled Pilot Readiness Checklist (Approximately 20 People)

Do not start a pilot until every applicable item is checked and signed off.
Twenty participants are suitable for controlled usability/functional
feedback, not load testing, security certification, or proof of production
readiness.

### Environment and data separation

- [ ] Dedicated staging environment with separate API, database, Redis,
  storage, email configuration, monitoring, and credentials.
- [ ] Staging cannot read/write production databases, accounts, messages,
  wallet data, secrets, or object storage.
- [ ] Test database names, roles, network boundaries, backups, and deletion
  jobs are verified against staging identity; no production data copied
  without an approved anonymization/privacy process.
- [ ] Wallet, paid gifts, purchases, and any unimplemented voice actions are
  disabled or explicitly labeled non-functional; no fake balance or
  transaction shown.
- [ ] Staging has known rollback, backup/restore validation, and an isolated
  data-cleanup procedure.

### Participants and account lifecycle

- [ ] Named pilot owner and support contact; access limited to authorized
  coordinators.
- [ ] Invitation process is opt-in and does not expose participant email or
  identity to other participants.
- [ ] Privacy notice and participant consent reviewed, including collected
  data, purpose, retention, support, deletion, and feedback use.
- [ ] Test email domain/provider and delivery templates verified; no
  production email list or unintended real recipient.
- [ ] Each participant receives a unique test account; no shared credentials,
  reused demo identities, or Admin/Moderator roles for ordinary participants.
- [ ] Registration, email verification, logout, session revocation, password
  recovery, and account deletion/cleanup have been rehearsed with test users.
- [ ] Onboarding instructions clearly identify staging and prohibited data
  (financial, highly sensitive, or third-party personal information).

### Privacy, feedback, and monitoring

- [ ] Bug report channel and feedback consent defined. Ask participants not
  to include passwords, tokens, recovery codes, private messages, or sensitive
  identity documents in reports.
- [ ] Feedback intake is access-controlled, retention-limited, and separated
  from production support records.
- [ ] Monitoring covers API errors, auth failures, rate limits, email status,
  database/Redis health, audit-write failures, and suspicious access without
  logging secrets or unnecessary message contents.
- [ ] On-call incident owner, escalation contacts, evidence preservation,
  participant communications, and incident decision log are ready.
- [ ] Kill switches can stop registration, login/refresh issuance, room joins,
  message sending, and any wallet/gift actions independently.
- [ ] Session revocation and credential/key rotation procedures have been
  rehearsed without relying on Redis as session authority.
- [ ] Rollback does not restore revoked sessions, duplicate ledger activity,
  or delete evidence needed for an incident.

### Stop criteria and exit

- [ ] Stop immediately on suspected cross-account data exposure, auth bypass,
  privilege escalation, refresh replay that produces multiple winners,
  unauthorized room/message access, data corruption, unexplained balance
  change, real payment activity, secret/token leakage, or audit integrity
  failure.
- [ ] Stop if staging contacts production or an unknown DB/Redis host, or if
  the environment identity guard fails.
- [ ] Stop if security controls silently fail open, monitoring is blind, or
  incident owner cannot be reached.
- [ ] On stop: disable affected write/auth capabilities, revoke impacted
  sessions, isolate staging, preserve logs/audit evidence, notify the owner,
  and do not perform broad cleanup until scope is understood.
- [ ] Resume only after root cause, impact assessment, corrective verification,
  owner/security approval, and participant communication where required.
- [ ] Close pilot only after feedback triage, test-account cleanup, data
  retention/deletion checks, and unresolved-risk review.

No participants were invited or contacted for this plan.

## 13. Unresolved Decisions

1. **Runner topology:** approve the recommended internal Compose test-runner
   network, or choose host-run tests bound to loopback-only ports. The current
   test Compose config supports neither test execution path end-to-end.
2. **Test DB identity format:** approve a per-run database naming convention,
   project ID prefix, port/service alias, and how CI run IDs map to those
   identities.
3. **Test roles:** choose bootstrap and restricted application/test roles,
   privilege boundaries, and a safe initialization mechanism. The current
   Compose file does not establish least privilege.
4. **Ephemeral credential handling:** approve how per-run test credentials
   are created, passed to Compose and removed without being logged or written
   into tracked files.
5. **Integration CI:** approve a Linux Docker-capable required CI job, its
   trigger policy, runtime budget, and who owns cleanup failures.
6. **Redis integration scope:** decide whether B0 provisions Redis now or
   keeps all tests mocked until a feature genuinely needs distributed Redis
   behavior. If provisioned, select image pin, auth, port/network policy and
   teardown.
7. **`.env` behavior:** approve disabling `.env` in `NODE_ENV=test` and
   requiring explicit test URLs for all real integrations.
8. **Test DB migrations:** approve use of Prisma migration deployment only
   against a preflight-verified disposable DB; define handling of test schema
   drift without using `migrate dev` or an implicit fallback.
9. **Flutter test harness:** confirm the test-only Dio adapter pattern and
   which feature slice owns first no-fallback widget tests.
10. **Pilot governance:** identify privacy/security owner, participant
    consent and data-retention policy, support owner, incident commander,
    approved features, and objective stop/resume authority.

## 14. Dependencies and Entry Criteria for B1

B1 must not begin until:

- B0 security acceptance criteria pass and are reviewed.
- The test target policy, Compose lifecycle, DB roles, cleanup, and CI job are
  approved and operationally demonstrated using only disposable test
  resources.
- CI has explicit test mode and both service-free and isolated integration
  jobs; no integration job silently skips.
- Test logs and Docker build context are verified not to contain real `.env`
  material or credentials.
- PostgreSQL integration tests prove connection identity, least privilege,
  test-only migration target, concurrent transactions, and scoped cleanup.
- Flutter repository/UI test conventions can prove success/empty/error states
  without runtime demo fallback.
- Authentication decisions in
  `docs/backend/BACKEND_PHASE_1B_IMPLEMENTATION_PLAN.md` are resolved or
  explicitly assigned; B0 itself does not resolve product decisions.
- Email provider/key-management prerequisites for auth implementation are
  approved; B0 uses fake delivery and test keys only.
- The owner separately approves B1 scope. This plan is not that approval.

## 15. Exact Inspected Scope and Verification Limits

### Authoritative context documents

- `docs/backend/BACKEND_PHASE_1A_CLOSURE_RECORD.md`
- `docs/backend/BACKEND_PHASE_1B_IMPLEMENTATION_PLAN.md` (targeted sections
  on B0, test isolation, entry criteria and unresolved risks)
- `docs/backend/REAL_DATA_TRANSITION_AUDIT.md` (targeted test/fallback and
  current integration findings)

### Test, environment and service configuration

- `apps/api/test/test-safety.setup.ts`
- `apps/api/test/app.e2e-spec.ts`
- `apps/api/test/openapi.contract.e2e-spec.ts`
- `apps/api/vitest.config.ts`
- `apps/api/vitest.config.e2e.ts`
- `apps/api/package.json`
- `apps/api/src/app.module.ts`
- `apps/api/src/config/environment.validation.ts`
- `apps/api/src/database/prisma.service.ts`
- `apps/api/src/database/redis.service.ts`
- `apps/api/prisma.config.ts`
- `apps/api/src/app.service.spec.ts` and
  `apps/api/src/app.controller.spec.ts` (mock/provider references inspected)
- `apps/api/src/config/environment.validation.spec.ts`
- `apps/api/src/config/cors.policy.spec.ts`
- `apps/api/src/common/filters/http-exception.filter.spec.ts`
- `apps/api/src/common/middleware/correlation-id.middleware.spec.ts`
- `.github/workflows/ci.yml`
- `infrastructure/docker/compose.phase2-test.yaml`
- `infrastructure/docker/compose.yaml`

### Flutter test/client configuration

- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/test/widget_test.dart`
- `apps/mobile/pubspec.yaml`

The target
`docs/backend/BACKEND_PHASE_1B_B0_IMPLEMENTATION_PLAN.md` did not exist before
this task. No tests, builds, Docker commands, SQL, Prisma operations, or
service connections were run. The `.env` file's presence was checked, but its
contents were not read. The Compose file was not started; database identity,
credentials, role privileges, service health, actual cleanup, and CI Docker
availability remain unverified.

## 16. Final Scope Statement

This deliverable is planning only. No application source, tests, Prisma
schema/migrations, infrastructure, Compose configuration, manifests,
lockfiles, environment files, or secrets were modified. No dependencies were
installed. No database or Redis was contacted. Docker was not started. No
authentication, data API, pilot account, invitation, or email was created.

The only file created for this task is
`docs/backend/BACKEND_PHASE_1B_B0_IMPLEMENTATION_PLAN.md`.
