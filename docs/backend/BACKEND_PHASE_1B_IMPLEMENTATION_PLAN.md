# AMIR CHAT — Backend Phase 1B Implementation Plan

**Mode:** Read-only repository assessment and planning  
**Prepared:** 2026-12-06  
**Implementation status:** Not started; this document does not authorize implementation

## 1. Executive Summary

Backend Phase 1A is formally closed. The repository currently has a NestJS
module skeleton and a health/readiness foundation, but it does not have a
working authentication, identity, session, MFA, or account-security system.
The `AuthModule`, `UsersModule`, and `AdminModule` are registered, but their
controllers and services are empty. The only persisted application model is a
minimal `User` with an ID, unique handle, display name, and timestamps.

The Flutter app has a home-first router and demo-oriented screens. It has no
sign-in, registration, recovery, or authentication-routing feature. The
shared API client currently covers health endpoints only.

The safest implementation order is to establish test and operational
prerequisites first; design additive identity and audit persistence; implement
verified registration/login and sessions; then recovery, role enforcement,
Admin MFA, legacy claims, and two-person bootstrap. PostgreSQL must remain the
authority for account and session state. Redis may support distributed
throttling and non-authoritative cache only.

No source, test, Prisma, migration, manifest, lockfile, environment, or
infrastructure file was changed for this plan. No service or database was
started or contacted.

## 2. Current Repository Findings

### Backend modules and providers

- `apps/api/src/app.module.ts` imports the `AuthModule`, `UsersModule`,
  `AdminModule`, and the other product modules.
- `apps/api/src/auth/auth.controller.ts` declares `@Controller('auth')` but
  has no routes. `apps/api/src/auth/auth.service.ts` is an empty injectable.
  `apps/api/src/auth/auth.module.ts` only wires those empty classes.
- `apps/api/src/users/users.controller.ts` and
  `apps/api/src/users/users.service.ts` are empty; the module only wires them.
- `apps/api/src/admin/admin.controller.ts` and
  `apps/api/src/admin/admin.service.ts` are empty; there is no bootstrap or
  role-management implementation.
- No guards, JWT strategy, password hashing, TOTP, refresh-token, session, or
  MFA implementation was found under `apps/api/src`.
- Other feature modules under `apps/api/src/` are structural modules, not
  evidence of completed account-security functionality.
- `apps/api/src/main.ts` installs a global `ValidationPipe`, the Phase 1A
  exception filter, CORS, and Swagger. These are useful foundations but do
  not provide authentication or authorization.

### Prisma and persisted identity

- `apps/api/prisma/schema.prisma` contains one model: `User`.
- Current fields are `id` (cuid primary key), `handle` (unique), `displayName`,
  `createdAt`, and `updatedAt`.
- `apps/api/prisma/migrations/20261130020734_init/migration.sql` creates that
  same table and unique handle index. No email, password, role, verification,
  session, MFA, recovery, claim, bootstrap, or audit model exists.
- No database contents were inspected. Therefore the actual deployed
  population, handle collisions under a future normalization policy, and any
  external evidence of legacy Admin/Moderator claims are unknown.

### PostgreSQL test environment and test safety

- `infrastructure/docker/compose.phase2-test.yaml` describes an isolated
  PostgreSQL 16.6 test service with required `PHASE2_TEST_DB_*` variables, a
  named test volume, an internal network, and no published host port.
  This is static configuration only; it was not started or validated here.
- That test Compose file does not define Redis.
- `apps/api/test/test-safety.setup.ts` rejects `NODE_ENV=production` and
  database/Redis URLs whose host is not localhost, `127.0.0.1`, or `::1`.
  It does not require `NODE_ENV=test`, enforce a dedicated test database name,
  or prove that a local URL points to an isolated database.
- `apps/api/test/app.e2e-spec.ts` overrides Prisma and Redis providers with
  mocks. Current E2E checks therefore exercise the API foundation without
  real database or Redis calls.
- `apps/api/vitest.config.ts` runs unit specs; `apps/api/vitest.config.e2e.ts`
  runs E2E specs. The API uses Vitest and Nest testing utilities.
- The mobile app has `apps/mobile/test/widget_test.dart`; the current
  repository inventory shows only this Flutter widget-test file.

### Redis and shared clients

- `apps/api/src/database/redis.service.ts` owns an `ioredis` client, uses
  `lazyConnect`, disables the offline queue, and catches connection/ping
  failures. It provides a connectivity check, not an auth throttle or
  authoritative session store.
- `apps/api/src/database/database.module.ts` globally provides Prisma and
  Redis; `apps/api/src/database/prisma.service.ts` wraps Prisma with the
  PostgreSQL adapter.
- `apps/api/src/app.service.ts` implements the Phase 1A health/readiness
  contract only. Its bounded readiness slots are not authentication sessions.

### Environment, shared contracts, and dependencies

- `apps/api/src/config/environment.validation.ts` validates `NODE_ENV`,
  CORS, port, Swagger, and PostgreSQL/Redis URL protocols. It has no auth key,
  mail-provider, encryption-key, or compromised-password-dataset validation.
- `apps/api/test/test-safety.setup.ts` is the current test host guard described
  above; the existing guard should be strengthened before auth integration
  tests are allowed to connect to anything.
- `packages/shared-types/src/index.ts` defines health/readiness and error
  envelopes only. `packages/api-client/src/index.ts` implements a health
  client only.
- `apps/api/package.json` currently has Nest, Prisma/PostgreSQL, ioredis,
  class-validator, Vitest, and related foundations. It does not currently
  declare an Argon2, JWT/signing, email-delivery, TOTP, or key-management
  implementation dependency.
- `apps/mobile/pubspec.yaml` includes Flutter, Riverpod, GoRouter, Dio,
  Socket.IO, and LiveKit packages. No platform secure-storage package is
  currently declared.

### Flutter authentication UI and routing

- `apps/mobile/lib/core/router/app_router.dart` starts at `/home` and defines
  home, discover, rooms, moments, profile, room detail, wallet, gifts, and
  settings routes. It has no auth redirect or protected-route policy.
- There is no `features/auth` screen or authentication route in
  `apps/mobile/lib/`. Searches for login/register/password/auth references
  found only demo/domain text, not an auth flow.
- `apps/mobile/lib/core/data/dio_client.dart` creates a basic Dio client with
  timeouts; it has no auth interceptor, refresh coordination, or secure token
  storage.

## 3. Implemented, Scaffolded, and Missing

| Area | Implemented | Scaffolded only | Missing |
|---|---|---|---|
| API foundation | Validation pipe, safe error envelope, CORS, correlation IDs, Swagger, health/readiness | `AuthModule`, `UsersModule`, `AdminModule` | Auth endpoints, guards, roles, identity lifecycle |
| Identity database | `User.id`, unique `handle`, `displayName`, timestamps | Initial Prisma migration | Email, verification, password hash, account status, role, claim records |
| Sessions | Nothing beyond bounded health probes | PostgreSQL and Redis providers | Access-token issuance/validation, refresh rotation, session records/revocation |
| Password security | Nothing | Global DTO validation foundation | Argon2id, compromised-password screening, recovery and password-change flows |
| MFA | Nothing | Empty Admin module | TOTP, encrypted secrets, replay prevention, recovery codes, reset workflow |
| Email | Nothing | None identified | Provider, verification/recovery delivery, outbox, bounce/abuse handling |
| Redis | Connectivity ping and lifecycle | Global service provider | Distributed throttles; it must not become session/revocation authority |
| Flutter | App shell, demo UI, GoRouter, Dio | None for auth | Auth screens, secure token handling, route gating, refresh coordination |
| Tests | Vitest unit/E2E, mocked providers, one mobile widget test | Isolated PostgreSQL Compose config | Auth tests, database integration suite, isolated Redis tests and enforced test-only connection guard |

## 4. Design Principles and Approved Decisions

The plan preserves the product/security decisions already approved:

- Login accepts handle or email. Email is required to activate an account and
  password recovery is email-based.
- Passwords have a minimum length of 15 characters and a maximum encoded size
  of 1024 UTF-8 bytes. Hash with Argon2id and check against a locally maintained
  compromised-password corpus.
- Roles are exactly `USER`, `MODERATOR`, and `ADMIN`; there is no
  `SUPER_ADMIN`. Admin accounts must complete MFA.
- Access tokens live 10 minutes. Refresh sessions have a 30-day absolute life,
  a 7-day idle timeout, and rotate on each genuine refresh use. A 30-second
  retry window and exactly-one-winner concurrent refresh behavior are required.
- Opaque refresh tokens are stored as digests in PostgreSQL. PostgreSQL is
  authoritative for session state and revocation. Redis is not authoritative.
- RS256 is provisional until key-management review.
- Admin MFA uses six-digit TOTP, 30-second period, SHA-1, and ±1 time-step
  tolerance; secrets use AES-256-GCM. Ten recovery codes use HMAC-SHA-256
  digests with a separate key. TOTP replay is prevented. Sensitive actions
  require MFA within the preceding 10 minutes. Reset needs independent proof
  and two approvals.
- Legacy user ID and display handle are preserved. No email, password, or
  verification timestamp may be invented. Claims without trusted automated
  evidence require manual independent review. Legacy Admin claims require two
  reviewers plus a Security Owner and an independent appeal reviewer. Hold
  identity/account changes while under review.
- Initial Admin bootstrap requires independent Operator and Approver,
  a fixed target User ID after registration and verified email, a one-time
  short-lived authorization stored as a digest and bound to that target and
  operation, and no Admin privilege until TOTP confirmation.
- Sensitive audit events have a 12-month initial retention target, restricted
  access, integrity protection, and no silent fail-open behavior.

## 5. Proposed Implementation Phases (Dependency Order)

Each phase below is a future proposal, not authorization to start it.

### Phase B0 — Decisions, isolated test harness, and security foundations

1. Resolve the open decisions in Section 18 before locking public contracts.
2. Strengthen test guards to require explicit test mode and an exact
   dedicated test database identity. Fail closed for missing, production,
   or unknown URLs.
3. Use the existing `compose.phase2-test.yaml` as a starting point for an
   isolated disposable PostgreSQL test service. Define a similarly isolated
   Redis test service only if a real Redis integration test needs it.
4. Build tests-first contract fixtures, transaction/concurrency helpers,
   fake email outbox, fake clock, key-provider interfaces, and test-only
   providers. Do not let unit/E2E tests construct production clients.
5. Approve an audit taxonomy, key ownership/rotation plan, and email-provider
   choice before implementation of sensitive flows.

**Acceptance:** Tests fail closed on production/unknown endpoints; E2E still
uses fakes; integration tests can only address a uniquely named disposable
test database/network; no auth secret is required to boot unrelated health
checks; decisions and threat model are reviewed.

### Phase B1 — Additive identity, persistence, and audit foundation

1. Approve a backfill plan after a sanitized data census in a non-production
   clone; do not infer legacy email or privilege.
2. Add new nullable identity fields and authentication/audit records with
   expand/contract migrations. Preserve each current `User.id` and `handle`.
3. Introduce canonical handle/email fields with a collision report and
   explicit resolution workflow before enforcing new unique constraints.
4. Make newly registered accounts default to `USER`. Existing users receive
   no elevated role without approved independent evidence.
5. Implement transactional audit/outbox persistence and fail-closed semantics
   for sensitive state changes.

**Acceptance:** Migration tests preserve IDs and handles; no synthetic emails,
passwords, verification dates, or elevated roles are introduced; duplicate
normalization cases are reported and block constraint rollout; audit failure
cannot produce a successful sensitive state transition.

### Phase B2 — Registration, verification, and primary login

1. Implement registration using handle, email, display name, and password.
2. Normalize identifiers under the approved policy; reject ambiguity and
   duplicate canonical identities.
3. Require email verification before account activation or session issuance.
4. Hash with Argon2id; enforce both password boundaries and local compromised
   password rejection.
5. Implement handle/email login with generic credential failure responses,
   rate limits, and no account-existence disclosure.
6. Require Admin MFA challenge completion before issuing an authenticated
   Admin session; do not issue a general access token after only the password
   factor for an Admin account.

**Acceptance:** Registration and login contract tests pass for canonical and
collision cases; unverified accounts cannot authenticate; secrets are never
logged; enumeration, throttling, password-boundary, compromised-password,
and Admin MFA-gating tests pass.

### Phase B3 — Access tokens, PostgreSQL sessions, refresh rotation, and logout

1. Introduce short-lived RS256 access tokens only after the key-management
   review. Keep signing keys outside source/config examples and include a
   `kid` for planned rotation.
2. Create PostgreSQL session/family state and opaque refresh tokens; store
   only refresh-token digests.
3. Implement row-locked/compare-and-swap rotation in a PostgreSQL transaction.
   The database transition, audit event, and successor digest must commit
   atomically.
4. Enforce 30-day absolute and 7-day idle expiry, session revocation, session
   listing, current-session logout, and logout-all.
5. Validate session/user state from PostgreSQL for protected requests if
   immediate revocation is required. Redis caches must never override a
   PostgreSQL revocation result.
6. Define transport by client: in-memory access tokens; platform-protected
   refresh storage for mobile; Secure, HttpOnly, SameSite cookies plus CSRF
   protection for browser clients. Never store browser refresh tokens in
   localStorage.

**Acceptance:** Real PostgreSQL integration tests prove only one state-changing
winner for concurrent refresh; old tokens cannot rotate again except the
explicitly approved same-operation retry; revocation, idle/absolute expiry,
logout, and logout-all are enforced by the API, not only the client.

### Phase B4 — Password recovery and security lifecycle

1. Add email-based recovery tokens stored as digests, one-time consumption,
   expiration, rate limits, and an asynchronous mail outbox.
2. Return the same public response shape and status for known and unknown
   account identifiers; keep observable timing bounded and avoid side
   channels in logs or email delivery.
3. Require verified email for recovery; re-check password policy and local
   compromised-password data when setting the new password.
4. Revoke existing sessions after password reset/change according to the
   approved policy and audit the transition.

**Acceptance:** Enumeration tests compare status/body and delivery behavior;
expired/replayed tokens fail; successful reset atomically consumes proof,
updates the Argon2id hash, records audit, and revokes required sessions.

### Phase B5 — Roles, Admin MFA, and step-up verification

1. Implement authorization guards/policies for exactly USER, MODERATOR, and
   ADMIN. Default deny; do not infer roles from client claims.
2. Implement Admin TOTP enrollment with a pending encrypted secret; activate
   only after a valid confirmation code.
3. Store TOTP secrets as AES-256-GCM ciphertext with versioned key reference,
   unique nonce, and account/purpose as authenticated associated data.
4. Enforce six-digit, 30-second, SHA-1 TOTP with ±1 step; atomically prevent
   reuse of a successfully accepted step.
5. Generate ten recovery codes once, show them once, persist only HMAC-SHA-256
   digests under a separate key, and consume one atomically per use.
6. Require recent MFA (within 10 minutes) for approved sensitive actions.
7. Reset Admin MFA only after independent proof and two distinct approvals;
   never let the target or one approver satisfy multiple reviewer roles.

**Acceptance:** Non-Admin cannot use Admin-only enrollment/operations;
Admin privileges remain unavailable until TOTP confirmation; replayed TOTP
and recovery codes fail atomically; step-up expires after 10 minutes; reset
requires independent evidence and two distinct authorized approvals.

### Phase B6 — Legacy claims and initial Admin bootstrap

1. Add a case-based manual review process for legacy identity/role claims;
   preserve existing User ID/handle and hold identity/account changes during
   review.
2. Enforce two independent reviewers plus Security Owner for legacy Admin
   claims and a separate independent appeal reviewer.
3. Build an audited bootstrap workflow requiring distinct Operator and
   Approver identities. Fix the target User ID only after registration and
   verified email.
4. Store one-time, short-lived, target- and operation-bound bootstrap
   authorization as a digest. Atomically consume it; Admin role activation
   follows TOTP confirmation only.

**Acceptance:** Reviewer-separation and appeal independence are enforced in
database constraints/transactions; bootstrap authorization cannot be replayed
or redirected to another user/operation; no privilege exists before verified
email and confirmed TOTP; all decisions are audited.

## 6. Proposed Database Model (No Schema Changes Made)

These are logical proposals; exact Prisma representation and migration order
require separate approval.

### Identity

- **User**: preserve existing `id`, `handle`, `displayName`, and timestamps.
  Add nullable canonical email, email verification timestamp, password hash,
  account state, role (`USER | MODERATOR | ADMIN`), and optional security
  version fields. Existing email/password/verification values remain null
  unless established through actual verified user action or trusted evidence.
- **EmailVerificationChallenge**: user ID, token digest, purpose, expiry,
  consumed timestamp, creation time, and delivery/outbox reference.
- **PasswordRecoveryChallenge**: user ID, token digest, expiry, consumed
  timestamp, creation time, and audit correlation. Never persist raw proof.
- **EmailOutboxMessage**: delivery purpose, recipient reference, template
  metadata, deduplication key, retry state, and timestamps; avoid logging
  tokens or full email content.

### Sessions and rotation

- **AuthSession**: opaque session ID, user ID, token-family ID, current
  refresh-token digest, creation time, last qualifying activity,
  absolute expiry, revocation time/reason, rotation version, and
  server-side recent-MFA state.
- **RefreshRotation/Idempotency record**: session/family reference, old token
  digest, idempotency-key digest, successor digest, rotation time, retry
  deadline, and outcome. No raw refresh token is stored.
- Add database uniqueness and transaction invariants so a consumed refresh
  digest can have at most one winning successor transition.

### MFA and governance

- **AdminMfaCredential**: user ID, encrypted TOTP secret, encryption key
  version, pending/active state, last accepted TOTP time step, enabled time,
  and reset state.
- **RecoveryCode**: user ID, HMAC digest, key version, consumed time, and
  creation batch. Store ten active codes at generation; store no plaintext.
- **MfaResetCase**: subject, independent proof references, state, approver
  identities, timestamps, and appeal reference.
- **LegacyClaimCase/Review**: claimant User ID, claim category, evidence
  references, hold state, independent reviewer decisions, Security Owner
  decision for Admin claims, and independent appeal outcome. Do not store
  unnecessary identity documents in the application database.
- **AdminBootstrapAuthorization**: fixed target User ID, operation, digest,
  expiry, one-time consumption, distinct Operator/Approver references, and
  TOTP-confirmation gate.

### Audit and throttling

- **SecurityAuditEvent**: event ID, event type, actor/subject references,
  timestamp, outcome, correlation ID, minimal structured metadata, sequence,
  previous integrity value, and integrity key/version reference. Never store
  passwords, token values, TOTP secrets/codes, recovery codes, or raw request
  bodies.
- Redis throttle keys should be pseudonymous (for example keyed hashes of
  canonical identifiers), bounded by TTL, and explicitly non-authoritative.

## 7. Proposed API Endpoint and DTO Contracts

All routes remain proposals under `/api/auth`, `/api/sessions`, or restricted
administrative namespaces. DTOs require strict allowlisting, length/format
validation, and stable error envelopes. Never include secrets in validation
messages.

| Proposed route | Request/response intent | Important gates |
|---|---|---|
| `POST /api/auth/register` | `handle`, `email`, `displayName`, `password`; return generic accepted result and verification-delivery state | Normalize/canonicalize; default USER; no active session before verified email |
| `POST /api/auth/email/verify` | Verification proof in POST body; return activation result | Digest lookup, expiry, one-time atomic consume |
| `POST /api/auth/login` | `identifier`, `password`, optional challenge response; return access/refresh pair or MFA challenge | Handle/email normalization; generic failure; rate-limited; Admin MFA gate |
| `POST /api/auth/refresh` | Refresh token plus stable idempotency key; return rotated tokens | Transactional single winner; 30-second retry policy; no token in logs |
| `POST /api/auth/password/recovery` | Email; always return enumeration-resistant accepted response | Verified email only; rate-limited; async mail |
| `POST /api/auth/password/recovery/complete` | Proof and new password | One-time proof; compromised-password check; session revocation |
| `POST /api/auth/password/change` | Current proof and new password | Authenticated; recent MFA for Admin; revoke/rotate sessions per approved policy |
| `GET /api/sessions` | List caller's active sessions with safe metadata | Never expose token digests or secrets |
| `DELETE /api/sessions/:sessionId` | Revoke one caller-owned session | Ownership check and audit |
| `POST /api/sessions/logout` | Revoke current session | Idempotent; PostgreSQL authoritative |
| `POST /api/sessions/logout-all` | Revoke all caller sessions | Recent MFA for Admin; atomic audit |
| `POST /api/auth/mfa/totp/enroll` | Start Admin TOTP enrollment; return one-time setup material | Admin identity; secret encrypted at rest; do not activate yet |
| `POST /api/auth/mfa/totp/confirm` | TOTP code to confirm enrollment | Atomic replay prevention; activate only after valid confirmation |
| `POST /api/auth/mfa/challenge` | Challenge response during login | Short-lived purpose-bound challenge; no general token before success |
| `POST /api/auth/mfa/recovery-code` | One recovery code | One-time atomic consume; audit without code |
| `POST /api/auth/mfa/recovery-codes/regenerate` | Recent-MFA proof | Invalidate old batch and return ten codes once |
| `POST /api/auth/mfa/reset-cases` | Independent proof and reason metadata | Two distinct approvals; hold and appeal workflow |
| `POST /api/admin/bootstrap/authorizations` | Fixed target User ID and operation | Operator/Approver separation; verified email; short expiry |
| `POST /api/admin/bootstrap/consume` | One-time authorization and TOTP confirmation | Digest verification, one-time atomic consume, no role before TOTP |
| `POST /api/account/legacy-claims` | Claim category and evidence references | Preserve ID/handle; hold changes; independent reviews |

**Transport note:** Mobile clients should keep access tokens in memory and
refresh tokens in platform secure storage. Browser clients should use Secure,
HttpOnly, SameSite cookies and CSRF protection. This transport decision needs
an explicit web/admin client contract before endpoint implementation.

## 8. Token Lifecycle and Refresh Concurrency

1. On successful verified-user login, create an `AuthSession` row in
   PostgreSQL and issue a 10-minute RS256 access token plus an opaque
   high-entropy refresh token. Persist only a cryptographic digest of the
   refresh token.
2. Access token claims should be minimal (`sub`, session ID, `jti`, `iat`,
   `exp`, role/version as needed). Do not put email or other unnecessary PII
   in tokens. RS256 remains provisional pending private-key storage, rotation,
   `kid`, compromise recovery, and verification-key distribution review.
3. Protected requests validate signature, issuer, audience, expiry, user
   status, and authoritative PostgreSQL session/revocation state if immediate
   revocation is required. A Redis cache must never turn a revoked session
   into an active one.
4. A refresh uses a PostgreSQL transaction and a row lock or conditional
   update on the current refresh digest/version. Only one transaction may
   consume the current digest and commit a successor. Save successor digest,
   audit event, and rotation/idempotency metadata atomically.
5. Enforce absolute expiration from original session creation (30 days) and
   idle expiry from last qualifying authenticated activity (7 days). Do not
   extend the absolute deadline during rotation.
6. Use a stable client-generated idempotency key for retries within the
   30-second window. A candidate design that stores no raw successor token is
   to derive the opaque successor deterministically with a dedicated
   KMS-held HMAC key from the prior refresh token plus the idempotency key,
   and store only its digest. Same-key retries return the same successor;
   a different key against an already-consumed token loses. This requires
   cryptographic review and approval; it adds a key-management requirement.
   The alternative—persisting a short-lived encrypted response—would conflict
   with a strict interpretation of “refresh tokens stored as digests only.”
7. Reuse after the retry window is replay. Define whether replay revokes only
   the affected token/session or the entire token family before implementation;
   recommended default is to revoke the family and emit a high-priority audit
   event, subject to owner approval.
8. Concurrent tests must prove exactly one database state transition winner
   against real isolated PostgreSQL. Mock-only tests cannot prove row-lock,
   uniqueness, and transaction semantics.

## 9. Password Hashing and Recovery

- Use Argon2id with a reviewed, benchmarked memory/time/parallelism profile
  appropriate to production limits. Rehash on login when policy parameters
  increase. Never log passwords or hashes.
- Define “15 characters” explicitly for Unicode (recommended: Unicode code
  points after rejecting invalid encoding, not UTF-16 code units). Compute
  the encoded UTF-8 byte length and reject values above 1024 bytes. Do not
  trim or silently normalize the password; preserve exact user input unless
  a separately reviewed normalization policy says otherwise.
- Check the exact password locally against an approved, versioned compromised
  password corpus. Do not send passwords or hash prefixes to a third party.
  Dataset provenance, update cadence, integrity checks, and offline behavior
  require an owner-approved source.
- Use generic login/recovery responses to limit account enumeration. Apply
  distributed throttling by IP/network and pseudonymous account key with
  progressive delay, not permanent lockouts that enable denial of service.
- Store recovery proof digests, use high-entropy one-time values, short
  expiry, atomic consumption, and an outbox for email delivery. Avoid tokens
  in query strings; keep browser referrers/analytics from capturing proof.
- Require verified email for recovery, and revoke affected sessions after
  successful reset. Treat provider errors as explicit failure; do not report
  delivery as successful unless accepted by the outbox/provider.

## 10. MFA Enrollment, Verification, and Recovery

1. MFA is mandatory for every account with role ADMIN and unavailable as an
   optional substitute for enforcing that requirement.
2. Enrollment creates a pending TOTP secret; encrypt with AES-256-GCM using a
   fresh nonce, key version, and authenticated account/purpose context. Show
   provisioning data only over an authenticated protected channel. Keep the
   secret pending until a correct code confirms it.
3. Validate a six-digit code using a 30-second step, SHA-1, and ±1 step.
   Persist the last accepted step and atomically require a strictly newer
   step to prevent replay, including concurrent submissions.
4. Issue ten independent high-entropy recovery codes once. Display them once,
   store only separate-key HMAC-SHA-256 digests, and atomically consume one
   per successful use. Regeneration invalidates the entire prior set.
5. Record a server-side `lastMfaVerifiedAt` only after successful verification.
   Sensitive operations require it to be no older than 10 minutes and must
   not trust a client-supplied timestamp.
6. MFA reset requires independent proof and two distinct approvals. Keep the
   account in a restrictive/held state until the approved recovery sequence
   completes. Define an independent appeal reviewer and prevent the target,
   Operator, Approver, and appeal reviewer from satisfying overlapping roles.
7. TOTP clocks, drift monitoring, key rotation, lost-device handling, support
   escalation, and emergency account recovery need operational runbooks.

## 11. Legacy Account Claims

- Preserve the current User ID and display handle; do not create a replacement
  identity to resolve a claim.
- Do not backfill email, password, email verification timestamp, or role from
  assumptions, a display name, or an unverified claim.
- Where automated trusted evidence is unavailable, create a review case and
  require manual, independent evidence review.
- Legacy Admin claims require two reviewers plus a Security Owner. Appeals
  must go to an independent reviewer who did not participate in the original
  decision.
- Hold identity/account changes while a case is open. The exact restrictions
  on continued login, messaging, or other existing product activity require
  an owner decision; the review hold must at minimum block identity mutation
  and privilege changes.
- Keep evidence access restricted and store references/minimal decision
  metadata rather than unnecessary sensitive documents.
- Audit case creation, evidence access, reviewer decisions, role assignment,
  holds, appeals, and closure.

## 12. Initial Admin Bootstrap

1. The target must be an existing fixed User ID with completed registration
   and verified email. No target may be selected by handle at authorization
   consumption time.
2. Require two distinct people in Operator and Approver roles. Neither can
   fulfill both roles; define Security Owner oversight and separation from
   legacy-claim review.
3. Generate one-time, short-lived authorization; persist only its digest,
   target User ID, operation, expiry, and one-time consumption state.
4. Bind approval evidence and authorization to the exact target and operation.
   Use a database transaction/unique constraint to prevent replay or target
   substitution.
5. Grant no Admin privilege when authorization is issued or consumed. Grant
   only after the target completes Admin TOTP enrollment and confirms a valid
   TOTP code.
6. Audit every approval, denial, expiration, consume attempt, and final role
   change. An unavailable audit store or approval record fails closed.

## 13. Audit Event Taxonomy and Integrity

### Initial event taxonomy

- `identity.registration.accepted`, `identity.email.verified`,
  `identity.email.verification_failed`
- `auth.login.succeeded`, `auth.login.failed`, `auth.login.throttled`
- `auth.password.changed`, `auth.password.recovery.requested`,
  `auth.password.recovery.completed`
- `session.created`, `session.refresh.rotated`, `session.refresh.replayed`,
  `session.revoked`, `session.logout_all`
- `mfa.enrollment.started`, `mfa.enrollment.confirmed`,
  `mfa.challenge.succeeded`, `mfa.challenge.failed`,
  `mfa.recovery_code.consumed`, `mfa.reset.requested`,
  `mfa.reset.approved`, `mfa.reset.completed`
- `identity.claim.opened`, `identity.claim.reviewed`,
  `identity.claim.appealed`, `identity.claim.closed`
- `admin.bootstrap.requested`, `admin.bootstrap.approved`,
  `admin.bootstrap.consumed`, `admin.role.granted`
- `security.throttle.unavailable`, `security.audit.write_failed`,
  `security.key.rotation`

### Integrity and access design

- Write audit events transactionally with the sensitive state transition or
  through a transactional outbox with equivalent atomic guarantees.
- Use append-only database permissions, restricted read roles, audited access,
  and a per-stream sequence/hash chain. Protect integrity keys separately in
  an approved KMS/HSM and periodically sign/export checkpoints to an approved
  tamper-resistant retention target.
- A database hash chain alone is tamper-evident only if its keys/checkpoints
  are protected independently; do not call it immutable or tamper-proof.
- Keep an initial 12-month retention target; legal/privacy requirements,
  deletion exceptions, backup retention, and audit export destination require
  review.
- Never log passwords, tokens, TOTP values/secrets, recovery codes, request
  bodies, or unredacted email content. Use minimal identifiers, outcome,
  correlation ID, event version, and reason code.
- If an audit write required for a sensitive success cannot be committed,
  do not issue a token, grant a role, consume bootstrap approval, or complete
  recovery. Alert operators through an independent monitored channel.

## 14. PostgreSQL and Redis Responsibility Boundaries

**PostgreSQL authoritative data:** users, canonical identifiers, roles,
verification state, password hashes, sessions, refresh digests/rotation
records, revocations, MFA state, recovery code digests, approval workflows,
audit events/outbox, and bootstrap/claim cases.

**Redis allowed:** distributed throttling counters, transient non-authoritative
cache, and short-lived coordination where loss/eviction cannot resurrect a
revoked session or bypass a security decision. Use bounded TTLs and
pseudonymous keys. Do not store authoritative refresh/session state there.

**Fail closed:** if a required distributed throttle or authoritative database
check is unavailable, deny or return an explicit service-unavailable result
for the sensitive action; never silently skip the control. Define safe
degraded behavior per endpoint, alert on it, and do not fall back to
per-process throttling that permits distributed bypass.

## 15. Threat Model and Abuse Cases

| Threat/abuse case | Required controls and evidence |
|---|---|
| Handle/email enumeration | Generic login/recovery response; normalized identifiers; timing and delivery tests |
| Password stuffing, brute force, denial-of-service lockout | Distributed IP and identifier throttles; bounded progressive delay; fail-closed dependency policy; no permanent attacker-triggered lock |
| Weak, oversized, or compromised passwords | Unicode/UTF-8 boundary tests; Argon2id; local corpus; no silent trim/normalization |
| Unverified email or account takeover | Verification required before activation; one-time digest proof; secure email delivery and replay tests |
| Refresh replay, race, theft, or lost response | PostgreSQL CAS/row lock; exactly one state-changing winner; digest-only storage; idempotency retry semantics; family response policy |
| Stolen/forged/expired access token | RS256 validation, issuer/audience/expiry, `kid` rotation, DB-backed session/revocation validation |
| Redis outage or bypass | Fail closed where distributed throttle is mandatory; PostgreSQL remains authoritative; outage tests |
| TOTP replay, clock drift, secret theft | AES-GCM, key separation/versioning, atomic accepted-step update, replay/clock tests |
| Recovery-code theft/reuse | One-time HMAC digest, constant-time comparison where applicable, atomic consume, regeneration invalidates old batch |
| MFA reset social engineering | Independent proof, two distinct approvals, separate appeal reviewer, held state, audit |
| Unauthorized role escalation/Admin bootstrap abuse | Default deny, no SUPER_ADMIN, distinct Operator/Approver, fixed target, one-time digest, TOTP gate |
| Legacy identity takeover/false claim | Preserve ID/handle, no fabricated data, independent evidence, reviewer separation, hold changes |
| Audit tampering or secret leakage | Append-only permissions, protected integrity key/checkpoints, access audit, redaction tests, fail-closed sensitive writes |
| Test environment accidentally reaches production | Required test mode, exact test URL/db identity, allowlisted host/network, integration canary, no inherited production env |
| Email link/token leakage | No tokens in logs/query strings/analytics/referrers; short-lived proof; one-time digest and delivery tests |
| Dependency/key compromise | Pinned reviewed dependencies, SBOM/vulnerability review, key rotation/revocation and incident runbooks |

## 16. Tests-First Strategy and Matrix

Write contract and negative tests before production code. Unit tests use fake
clock, fake Argon2 adapter, deterministic test keys, mocked outbox, and
provider fakes. PostgreSQL transaction invariants require integration tests
against the isolated test database. Redis distributed throttling requires an
isolated Redis test service or an explicitly justified compatible fake;
fakes alone do not prove cross-process atomicity.

| Test layer | Required cases |
|---|---|
| Unit — identifiers/passwords | Handle/email normalization; ambiguous identifier rejection; case/Unicode/IDN collision policy; exactly 15-character boundary; just under/over 1024 UTF-8 bytes; invalid Unicode handling; compromised password rejection; password not trimmed or logged |
| Unit — verification/recovery | Unverified-email login denial; one-time/expired verification; recovery response identical for known/unknown emails; proof digest only; outbox failure does not report delivery success |
| Unit — sessions | Access lifetime 10m; refresh absolute 30d; idle 7d; old token replay; logout current; logout-all; revoke another caller's session denied; server-side revocation |
| PostgreSQL integration | Concurrent refresh exactly one state-changing winner; idempotent retry only for same operation within 30s; distinct-key replay loses; atomic rotation/audit/outbox; conditional revocation; simultaneous TOTP step/recovery-code consume exactly once |
| Unit/integration — MFA | Admin-only TOTP enrollment; no role before confirmed TOTP; ±1 step acceptance and outside-window rejection; six-digit format; TOTP replay prevention; ten recovery codes; one-time recovery use; regeneration invalidation; step-up at/after 10m boundary; reset requires two distinct approvals and independent proof |
| Unit/integration — legacy/admin | Reviewer separation; Security Owner required for legacy Admin claims; independent appeal reviewer; identity hold; bootstrap Operator/Approver separation; fixed target and operation binding; one-time expiry/replay; no Admin role before verified email and TOTP |
| Redis integration | Distributed counters across independent clients/processes; expiry and key pseudonymization; unavailable Redis fails closed for required throttled actions; no session/revocation authority |
| E2E | Register → verify → login → refresh → session list/revoke → logout; recovery enumeration resistance; Admin MFA challenge/step-up; role denial; claims/bootstrap approvals; stable safe error envelopes |
| Security/regression | Secret redaction in logs/errors; mass assignment blocked; CSRF for browser cookie flow; CORS; rate limiting; malformed JWT/`kid`; key rotation; replay and race cases; audit access control/integrity; no SUPER_ADMIN paths |
| Flutter widget/integration | Auth route redirect, loading/error states, verification and recovery flows, secure-storage abstraction, refresh single-flight, logout token wipe, deep-link proof handling, offline behavior without token leakage |

## 17. Isolated Test Database Strategy

1. The existing `infrastructure/docker/compose.phase2-test.yaml` is a useful
   static starting point: pinned PostgreSQL image, required `PHASE2_TEST_*`
   inputs, internal-only network, and separate named volume. It has not been
   started or validated, and this plan does not authorize starting it.
2. Before any future test execution against PostgreSQL, strengthen
   `apps/api/test/test-safety.setup.ts` to require `NODE_ENV=test`, an explicit
   dedicated test URL/database identity, and a known test-only host/network.
   Reject empty URLs, production-like database names, unknown hosts, and
   inherited production settings. Do not print URL credentials in failures.
3. Prefer a disposable CI/local test database and role with no access to
   developer, staging, or production databases. Reset only that explicitly
   named disposable database. Do not rely on localhost alone as proof of
   isolation.
4. Keep current API E2E provider overrides for tests that do not need
   persistence. Add PostgreSQL integration tests only for transaction,
   constraint, locking, and migration behavior that mocks cannot establish.
5. Add a separate isolated Redis test service only for distributed throttle
   behavior; use a dedicated network and unique key prefix/database. Keep
   PostgreSQL as the only source of session/revocation truth.
6. Make test setup fail before Nest providers or Prisma/Redis clients are
   constructed. Never load a developer `.env` into CI auth tests. Ensure
   cleanup affects only resources explicitly named for the test run.
7. Test migration and rollback on a disposable clone before any shared
   environment. No SQL/migration execution is part of this planning task.

## 18. Secrets, Key Management, Email, and Operational Prerequisites

Required before production implementation:

- **Argon2id:** choose and pin a maintained implementation after security
  review; benchmark parameters on deployment hardware and set resource limits.
- **RS256:** approve KMS/HSM or another managed private-key store, public-key
  distribution, `kid`, rotation overlap, compromise revocation, and backup
  policy. RS256 remains provisional until this review.
- **TOTP AES-256-GCM key:** dedicated key, versioning/rotation and re-encryption
  procedure; never reuse signing or recovery-code keys.
- **Recovery HMAC-SHA-256 key:** separate versioned key and rotation/verification
  overlap plan.
- **Refresh idempotency derivation key:** only if the deterministic retry
  design in Section 8 is approved; distinct from all other keys, held in
  KMS/HSM, with a plan for key rotation during the 30-second retry period.
- **Email provider:** select a transactional provider, domain ownership,
  SPF/DKIM/DMARC, bounce/complaint handling, delivery monitoring, local
  development sink, rate limits, and data-processing review. None is
  currently integrated.
- **Compromised password dataset:** trusted local source, license/provenance
  review, update/signature process, offline cache, and fail behavior.
- **Audit operations:** restricted roles, integrity key/checkpoints, retention,
  backups, monitoring/alerting, and approved tamper-resistant export
  destination.
- **Environment:** add future validated secret/key references through an
  approved secret manager. Do not put real keys in `.env`, source, test
  fixtures, CI logs, or this plan.
- **Mobile/web:** choose platform secure-storage integration and browser
  cookie/CSRF/BFF policy. Current Flutter dependencies do not include secure
  storage.
- **Operations:** account-support playbooks, compromised-account response,
  key rotation/revocation, email outage, Redis outage, database outage, audit
  failure, MFA recovery, and incident escalation.

## 19. Rollback and Recovery Strategy

- Use additive expand/contract schema changes; deploy code that tolerates
  nullable new identity fields before enforcing new constraints.
- Before backfill, take and validate a recoverable backup of a non-production
  clone and produce a collision report. Never bulk-invent identity values.
- Prefer forward-fix migrations; destructive rollback is not assumed safe once
  account/security events or tokens have been issued.
- Gate new auth flows behind explicit rollout controls; do not enable Admin
  privileges or mandatory login redirection before verified recovery and
  support paths are tested.
- For a failed deployment, disable new registrations/refresh issuance through
  a safe operational gate, preserve existing PostgreSQL session/audit records,
  and roll application code back only if the schema remains backward
  compatible. Do not silently restore revoked sessions.
- On signing/encryption key compromise, revoke/rotate keys and sessions as
  applicable, require password/MFA recovery when needed, and preserve incident
  audit evidence. Define exact blast-radius procedures before launch.
- Document restoration of the test DB only for the isolated named test
  volume; never use broad Docker volume deletion or shared environment reset.

## 20. Unresolved Decisions and Risks

1. **Identifier normalization:** handle character set/case-folding, email
   canonicalization, IDN handling, whether `@` is forbidden in handles, and
   collision resolution for existing records.
2. **Legacy account access:** the exact behavior for unclaimed legacy users
   (login hold, product access, migration timing) and evidence sources are
   unknown. No database rows were inspected.
3. **Refresh retry semantics:** define what the 30-second retry means, stable
   idempotency-key generation/storage, response behavior for same-key retry,
   different-key replay, and token-family revocation. Approve or reject the
   deterministic HMAC successor candidate and its additional key.
4. **Access revocation:** whether every protected request checks PostgreSQL
   immediately or accepts up to the 10-minute access-token lifetime; the
   latter is not immediate revocation.
5. **Session idle activity:** define which authenticated requests refresh the
   7-day timer and whether activity is exact per request or has an approved
   write-coalescing tolerance.
6. **Password character definition:** confirm Unicode code-point count versus
   grapheme-cluster count for the 15-character minimum and normalization
   policy. UTF-8 byte maximum is fixed at 1024.
7. **Recovery code policy:** whether a recovery code can complete login only
   or also satisfy the recent-MFA requirement; how remaining codes are shown
   and when the user is forced to regenerate.
8. **MFA reset independent proof:** acceptable proof types, identity-review
   standards, approver authority, reviewer separation, hold duration, and
   appeal operations.
9. **Admin bootstrap governance:** who may be Operator, Approver, and Security
   Owner before the first Admin exists; how independent people are verified;
   emergency continuity and audit retention.
10. **Audit integrity:** approved KMS/HSM and external tamper-resistant
    checkpoint destination; legal retention/deletion requirements and who
    may read/export records.
11. **Email provider:** provider, domain, region, data retention, local/test
    sink, deliverability and outage behavior.
12. **Key management:** RS256 remains provisional; key service, key IDs,
    rotation windows, disaster recovery, and separation of duties are not
    selected.
13. **Redis fail-closed scope:** endpoints that must return service-unavailable
    when distributed throttling is down, alert thresholds, and recovery
    behavior.
14. **Web token transport:** BFF/cookie/CSRF design for Web and Admin must be
    confirmed; mobile secure-storage dependency is not selected.
15. **Role semantics:** exact Moderator/Admin permission matrix, role-change
    approvals, immediate permission revocation, and audit policy.
16. **Audit outage response:** which security events block a request and
    independent operator alert channel.
17. **Test infrastructure:** validate the existing Phase 2 test Compose
    configuration, determine CI lifecycle and unique database naming, and
    design isolated Redis integration tests.

## 21. Acceptance Criteria by Phase

| Phase | Must be true before sign-off |
|---|---|
| B0 | Open decisions assigned; test guard fails closed; isolated test resource strategy reviewed; threat model and key/email prerequisites approved |
| B1 | Additive migration preserves current User IDs/handles; no invented identity or privilege; collisions are resolved explicitly; audit writes are protected |
| B2 | Registration/verification/login enforce approved normalization, password rules, local compromised checks, generic failures, throttling, and Admin MFA gate |
| B3 | 10m/30d/7d lifetimes enforced; PostgreSQL session/revocation authority; digest-only refresh persistence; one state-changing concurrent winner; retry/replay policy tested |
| B4 | Recovery enumeration resistance; digest-only, expiring, one-time proof; verified email gate; atomic password/session/audit updates |
| B5 | Exact role set/default deny; Admin TOTP enrollment and replay prevention; ten one-time recovery codes; 10-minute step-up; reset two approvals |
| B6 | Legacy identity preserved and held during review; reviewer/appeal separation enforced; bootstrap target and operation bound; no Admin before verified email and TOTP |

Every phase additionally requires build, lint, focused unit tests, relevant
PostgreSQL/Redis integration tests, API E2E tests using test-only providers,
security review, redaction review, and documented rollback/recovery evidence.

## 22. Recommended First Implementation Slice

After explicit owner authorization and decision of the B0 prerequisites, begin
with a narrowly scoped **test-safety and verified-registration slice**:

1. First add tests proving test configuration rejects production/unknown
   database and Redis endpoints and accepts only the unique isolated test
   resources.
2. Add contract tests for canonical handle/email uniqueness, password
   character/UTF-8 byte boundaries, compromised-password rejection, and
   verification-before-activation.
3. Implement only the additive persistence needed for a new `USER`
   registration, digest-backed email verification challenge, and transactional
   outbox; preserve existing users unchanged.
4. Implement registration and verification endpoints without session issuing,
   Admin roles, MFA, legacy claims, or bootstrap.
5. Verify the flow against isolated PostgreSQL integration tests and mocked
   email delivery; do not connect to production or an unknown host.

This slice is recommended because it establishes the identity and testing
invariants on which login and sessions depend, while keeping legacy accounts
and privilege workflows outside its blast radius. It is not approved work
until the owner explicitly authorizes implementation.

## 23. Scope and Safety Record

This task was inspection and planning only. No source code, tests, Prisma
schema, migrations, package manifests, lockfiles, environment files, Docker
configuration, or infrastructure files were changed. No dependencies were
installed or updated. No SQL/migration was executed. No Docker container was
started or stopped. No PostgreSQL, Redis, production service, or secret was
accessed. Backend Phase 1B implementation has not started.

The only intended created file is
`docs/backend/BACKEND_PHASE_1B_IMPLEMENTATION_PLAN.md`.
