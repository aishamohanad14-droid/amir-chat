# AMIR CHAT — Phase 2.3

# Consolidated Authentication Schema and Synthetic Test Specification

**Status:** Design only. This document does not approve implementation.
It contains no executed migration, SQL, schema edit, fixture, seed, secret,
database connection, Docker change, or dependency change.

## 1. Scope and evidence

This specification consolidates the current repository baseline with the
owner-approved identity policies for review. It is intentionally incomplete
where the source prompt does not provide a final Gate C or Gate D decision.
Such items are marked `UNKNOWN`, not inferred.

No database was connected or queried. No Prisma command was run. No `.env`
file or secret was read.

## 2. Repository baseline

### 2.1 Current Prisma and migration state

`apps/api/prisma/schema.prisma` has one model:

| Model/field        | Current type or constraint              |
| ------------------ | --------------------------------------- |
| `User.id`          | `String`, primary key, `cuid()` default |
| `User.handle`      | `String`, exact unique constraint       |
| `User.displayName` | `String`                                |
| `User.createdAt`   | `DateTime`, database default `now()`    |
| `User.updatedAt`   | `DateTime`, `@updatedAt`                |

The only migration is
`apps/api/prisma/migrations/20261130020734_init/migration.sql`. It creates the
`User` table and exact `User_handle_key` index. It has no seed rows, no FKs,
and no other tables. Migration lock/provider metadata declares PostgreSQL.
This proves only the clean migration baseline, not live database contents,
migration state, or row counts.

### 2.2 API baseline

The NestJS API reuses:

- `AppModule` and global `ConfigModule`
- a global `ValidationPipe` with `whitelist`, `forbidNonWhitelisted`, and
  `transform`
- a global HTTP exception filter
- Swagger bearer metadata
- CORS from `CORS_ORIGINS`
- `PrismaService` with the PostgreSQL adapter
- `RedisService` with lazy ioredis connection
- a global `DatabaseModule`

These are useful foundation pieces, but they do not provide authentication.
The Auth and Users controllers/services are empty placeholders. Their modules
are registered by `AppModule`. No JWT guard, password service, MFA service,
role decorator, auth DTO, session repository, or user identity query exists.

The Redis service warns and continues when Redis is unavailable. Its behavior
must not become an auth fail-open mechanism. Auth-specific distributed
throttling will require a deny/controlled-503 policy.

### 2.3 Tests and clients

- Vitest unit configuration includes `**/*.spec.ts`.
- Vitest E2E configuration includes `**/*.e2e-spec.ts`.
- One unit spec mocks Prisma and Redis and tests the root/health controller.
- One E2E spec tests only `/api` and `/api/health`.
- There are no identity, migration, concurrency, MFA, claim, or security tests.

Web and Admin only expose health clients and health types. Flutter exposes
Dio and GoRouter scaffolding, one home route, and no secure-storage or auth
interceptor. The shared API client package has no identity contracts.

### 2.4 Reusable foundation and required additions

Reusable:

- Nest module/bootstrap/validation/CORS/Swagger structure
- Prisma/Redis infrastructure services
- workspace/package structure
- Web and Admin separate Next.js apps
- Flutter Dio/GoRouter/Riverpod structure
- Docker PostgreSQL 16.6 test environment, when future implementation is
  separately approved

Not reusable as authentication:

- empty Auth/Users modules
- exact `User.handle` constraint
- health-only clients
- Swagger bearer metadata
- frontend scaffold route/permission types

These require reviewed design and implementation.

## 3. Approved identity policies

### Gate A — Handle and identity

The approved handle policy is:

- 3–30 Unicode code points
- NFC normalization
- full Unicode case folding for the canonical value
- canonical function `NFC(full_casefold(NFC(display_handle)))`
- preserve display spelling, with the exact storage representation still
  pending owner approval
- letters and decimal digits plus underscore/hyphen
- underscore/hyphen only between alphanumeric code points
- no repeated or adjacent separator combinations unless explicitly approved
- combining marks only after a base letter
- no leading marks, marks after digits/separators, whitespace, controls,
  invisible characters, bidi controls, or default-ignorable characters
- display UTF-8 maximum 120 bytes
- canonical UTF-8 maximum 256 bytes
- reserved-name registry
- UTS #39 confusable detection
- no automatic account merge or rename
- database unique canonical handle constraint
- PostgreSQL `LOWER()` is not a substitute
- pinned Unicode/UTS #39 versions and reviewed upgrades
- one canonicalization implementation used by registration, login, handle
  change, and migration preflight

The report makes no approval of the unresolved display-storage choice. The
technical recommendation is to store the display handle after NFC while
preserving meaningful user-entered spelling, and to store canonical handle
separately. This must be owner-approved before implementation.

### Gate B — Password and MFA

The approved policies are:

- minimum password length 15
- Argon2id password hashing
- TOTP SHA-1
- six TOTP digits
- 30-second TOTP period
- ±1 time-step validation window
- ten one-time recovery codes
- TOTP replay prevention
- externally managed encryption key for TOTP secrets
- key versioning and audited key rotation
- per-session MFA assurance
- recovery codes stored as digests
- audit MFA enrollment, confirmation, disable, reset, and recovery use

The exact Argon2id cost, maximum password length, compromised-password check,
TOTP encryption AEAD, KMS provider, recovery-code format, MFA reset authority,
and 30-day refresh absolute/sliding semantics require explicit decisions.

## 4. Consolidated proposed Prisma design

The following is a design proposal, not a Prisma schema. It can be translated
into Prisma only after owner approval and migration preflight.

### 4.1 User

Preserve `id`, `handle`, `displayName`, `createdAt`, and `updatedAt`.

Recommended additions:

| Field                   | Proposed purpose                                                                   |
| ----------------------- | ---------------------------------------------------------------------------------- |
| `handleNormalized`      | Canonical handle, unique, indexed                                                  |
| `email`                 | Display/original email, nullable for legacy rows                                   |
| `emailNormalized`       | Domain-normalized address preserving case-sensitive local-part                     |
| `emailVerifiedAt`       | Successful verification timestamp; nullable                                        |
| `status`                | `PENDING_VERIFICATION`, `ACTIVE`, `SUSPENDED`, `DISABLED`, `LEGACY_CLAIM_REQUIRED` |
| `lastPasswordChangedAt` | Credential/security timestamp                                                      |

Existing users must not be assigned email, verification status, credential,
or active status solely by migration. Legacy rows without trustworthy email or
proof remain `LEGACY_CLAIM_REQUIRED`.

Handle display storage is `UNKNOWN` pending Gate A decision:

- Option A: preserve original user spelling
- Option B: store NFC-normalized display spelling

Option B is the recommended deterministic representation. It cannot be
approved or implemented until the owner confirms that no original spelling
information must be retained.

### 4.2 UserCredential

One-to-one with `User`:

| Field                 | Design                     |
| --------------------- | -------------------------- |
| `id`                  | Stable UUID/CUID           |
| `userId`              | Unique FK                  |
| `passwordHash`        | Encoded Argon2id hash only |
| `passwordChangedAt`   | Security timestamp         |
| `createdAt/updatedAt` | Lifecycle timestamps       |

Password plaintext, Argon2id parameters without a valid encoded hash, and
credential-less legacy state must never be treated as error/fallback.

### 4.3 AuthSession

One session represents one browser/device authorization context:

| Field                    | Design                                       |
| ------------------------ | -------------------------------------------- |
| `id`                     | Primary key and `sid`                        |
| `userId`                 | Indexed FK                                   |
| `createdAt`              | Session creation                             |
| `lastUsedAt`             | Last accepted authenticated use              |
| `idleExpiresAt`          | 7-day sliding boundary                       |
| `absoluteExpiresAt`      | Approved fixed/sliding 30-day interpretation |
| `mfaVerifiedAt`          | Completed MFA assurance for this session     |
| `mfaMethod`              | TOTP or approved future factor               |
| `revokedAt/revokeReason` | Revocation state                             |
| `deviceLabel/platform`   | Optional bounded metadata                    |

The MFA assurance fields are required for every Admin session. A password-only
or pending-MFA session must not receive the Admin audience.

### 4.4 RefreshToken

Opaque high-entropy refresh value, SHA-256 or stronger approved digest storage:

| Field                   | Design                          |
| ----------------------- | ------------------------------- |
| `id`                    | Stable ID                       |
| `sessionId`             | Indexed FK                      |
| `tokenHash`             | Unique digest                   |
| `issuedAt/expiresAt`    | Fixed and idle boundaries       |
| `consumedAt/revokedAt`  | Replay/revocation state         |
| `replacedByTokenId`     | Unique successor relation       |
| `rotationOperationHash` | Optional idempotency-key digest |

Rotation is transactionally compare-and-swap. Concurrent second use does not
create a second successor. Lost-response behavior requires owner approval:
bounded idempotency is recommended, or fail-closed session invalidation.
Raw successor values are not persisted in ordinary database fields.

### 4.5 Roles

Recommended server-controlled `Role` and `UserRole`:

- stable role codes `USER`, `MODERATOR`, `ADMIN`
- no `SUPER_ADMIN`
- unique `(userId, roleId)`
- assignment actor, timestamp, revoked timestamp, and audit reference
- public registration assigns only `USER`
- no role fields accepted from DTOs/client state
- role changes occur through a controlled provisioning workflow

Concrete product capabilities for MODERATOR/ADMIN remain `UNKNOWN` until
specified. The database may establish roles before product endpoints are
created, but it must not invent permissions.

### 4.6 Email verification and reset

Separate purpose-specific records:

`EmailVerificationToken`

| Field                        | Design                       |
| ---------------------------- | ---------------------------- |
| `id`                         | Stable ID                    |
| `userId`                     | Indexed FK                   |
| `tokenHash`                  | Unique digest                |
| `createdAt/expiresAt/usedAt` | Lifecycle                    |
| `emailNormalized`            | Address bound to the request |
| `purpose`                    | Fixed email verification     |

`PasswordResetToken`

| Field                        | Design               |
| ---------------------------- | -------------------- |
| `id`                         | Stable ID            |
| `userId`                     | Indexed FK           |
| `tokenHash`                  | Unique digest        |
| `createdAt/expiresAt/usedAt` | Lifecycle            |
| `purpose`                    | Fixed password reset |

Raw tokens must not be stored. Verification and reset must use separate
purposes, endpoints, and digests. Successful reset consumes the token and
revokes sessions.

### 4.7 TOTP and recovery

`MfaFactor`:

- user FK
- factor type fixed `TOTP`
- encrypted secret
- AEAD algorithm/key version/nonce
- pending/confirmed/disabled timestamps
- replay counter `lastAcceptedStep`
- unique active TOTP constraint

`MfaRecoveryCode`:

- user/factor FK
- code digest
- batch ID
- created/used timestamps
- exactly ten codes per active batch
- old batch invalidated on regeneration

Raw secret, OTP, recovery code, nonce, and plaintext key must never be stored
together or logged.

### 4.8 LegacyClaim

`LegacyClaim`:

- target legacy `userId`
- claim state `PENDING`, `UNDER_REVIEW`, `APPROVED`, `REJECTED`, `EXPIRED`
- evidence reference, not raw documents
- requester/reviewer/approver IDs
- reason code
- request/expiry/decision timestamps
- one-time completion marker
- audit/correlation reference

Claim transitions require independent authorization. If proof is insufficient,
the flow remains in manual review and never verifies email or creates
credentials.

### 4.9 Email outbox

A delivery outbox is required but is not explicitly present in the baseline.
Recommended fields:

- stable event ID
- purpose
- user/recipient reference
- provider event state
- retry count, next attempt, locked state
- created/updated/accepted/failed timestamps
- allowlisted delivery metadata
- encrypted short-lived payload or no raw token payload

Provider acceptance must be distinct from local queue acceptance. Do not claim
email delivery before provider acceptance. Raw verification/reset tokens must
not be stored in ordinary outbox content or logs.

### 4.10 Audit events

Recommended append-oriented `AuthAuditEvent`:

- event type and timestamp
- actor/target user IDs
- session ID
- claim/reviewer/approval references
- provider outcome
- coarse request/correlation metadata
- retention and access classification

Do not log passwords, raw tokens, cookies, OTP values, recovery codes,
TOTP secrets, private keys, or unredacted request bodies.

## 5. Proposed API contract

The following routes are proposals only. Runtime Swagger has no auth
endpoints today.

| Route                                   | Proposed behavior                                                 |
| --------------------------------------- | ----------------------------------------------------------------- |
| `POST /api/auth/register`               | Handle/email/password; create pending account and USER role only  |
| `POST /api/auth/verify-email`           | Purpose-bound verification, atomic single use                     |
| `POST /api/auth/verification/resend`    | Generic, rate-limited response                                    |
| `POST /api/auth/login`                  | Handle or verified email; pending/unverified gets generic failure |
| `POST /api/auth/mfa/challenge/verify`   | Complete TOTP for scoped pre-auth session                         |
| `POST /api/auth/refresh`                | Rotate refresh token and preserve/lift MFA assurance              |
| `POST /api/auth/logout`                 | Revoke current session family                                     |
| `POST /api/auth/logout-all`             | Revoke approved session set                                       |
| `GET /api/auth/me`                      | Server-derived current status/roles                               |
| `POST /api/auth/password/reset/request` | Generic, verified-email-only response                             |
| `POST /api/auth/password/reset/confirm` | Consume reset token, change password, revoke sessions             |
| `POST /api/auth/legacy-claims`          | Begin safe claim; no proof means review                           |

Error bodies must avoid account enumeration. Generic conflict/errors should
avoid exposing whether handle or email is in use. Exact HTTP status mapping
requires owner/API contract approval.

## 6. Authentication flow design

### 6.1 Registration

1. Validate handle, email, display name, and password.
2. Canonicalize handle through the shared pinned implementation.
3. Canonicalize domain only for email; preserve local-part exact bytes.
4. Apply distributed abuse controls before Argon2id.
5. Hash the password using Argon2id.
6. Transactionally create pending user, credential, USER role, verification
   token digest, and outbox event.
7. Unique database constraints arbitrate duplicate handle/email reservations.
8. Do not create an authenticated session or mark email verified.

Email delivery failure leaves the account pending and must not claim success.

### 6.2 Login

1. Detect handle or email format and canonicalize.
2. Resolve verified email only when `emailVerifiedAt` is set.
3. Use generic credential failure for unknown/wrong/pending/disabled accounts.
4. Verify Argon2id password.
5. For ADMIN, issue only a scoped MFA challenge.
6. Do not issue a full Admin access/refresh credential until TOTP success.
7. Create session and rotateable refresh state only for accepted account
   policy.

### 6.3 MFA

Every Admin session must carry server-authoritative MFA assurance. TOTP replay
is prevented by atomic `lastAcceptedStep` update. ±1 step validation does not
permit reuse of an older or already accepted step.

Recovery codes are single-use digests. MFA reset requires independent
authorization; password reset alone is insufficient.

### 6.4 Refresh and logout

Access JWT lifetime is 10 minutes. Refresh lifetime is 30 days and idle timeout
is 7 days. The owner must confirm fixed absolute vs sliding 30-day semantics.

Logout revokes the current session/family. Logout-all behavior and whether the
calling session survives require approval. Refresh reuse revokes the affected
family/session and emits a security audit event.

### 6.5 Legacy claim

Claim is PENDING → UNDER_REVIEW → APPROVED/REJECTED/EXPIRED. Manual approval
does not create credentials or activate the account. It permits a separate
verified-email/password setup flow. Concurrent claims and duplicate completion
must be race-safe.

## 7. Browser architecture

Next.js BFF is the preferred architecture to evaluate but is not selected.
Actual deployment hostnames, same-site/cross-site relationships, reverse
proxy, server runtime, and domains are required.

Direct API fallback must use HttpOnly/Secure cookies, reviewed SameSite,
exact CORS allowlist, Origin checks, and CSRF protection. Refresh credentials
must not be stored in localStorage or sessionStorage.

Web and Admin sessions may be separate. UI permission types do not enforce
authorization.

## 8. Synthetic test specification

All future tests use `example.test`, synthetic IDs, dummy hashes, synthetic
TOTP seeds, and synthetic credentials. No real user data or production tokens.

### 8.1 Identity and handle

- exact duplicate and canonical duplicate
- NFC/decomposed equivalents
- full casefold expansion
- Arabic base plus valid marks
- leading marks and marks after separators/digits
- Latin/Arabic coexistence
- confusable reserved names
- length 2/3/30/31 code points
- display/canonical 120/256-byte boundaries
- `_`/`-` boundaries and adjacency
- whitespace, controls, bidi, emoji, punctuation, and default-ignorable
  rejection
- Unicode version upgrade/collision report

### 8.2 Email

- domain case-only normalization
- exact local-part case
- dots and plus tags preserved
- IDNA/domain equivalence
- pending reservation and expiry
- simultaneous duplicate registration
- verification expired/replayed/wrong-purpose
- email changed during verification
- resend/rate-limit/account enumeration
- no verification inferred from historical data

### 8.3 Password and login

- 14/15-character boundaries
- passphrase support
- no composition-rule rejection
- Argon2id hash and dummy-hash timing
- handle login
- verified email login
- unverified email rejection
- unknown/wrong/pending/suspended generic response
- Redis unavailable fail behavior

### 8.4 MFA

- pending/confirmed/disabled TOTP states
- ±1 step boundary
- replay in parallel
- `lastAcceptedStep` monotonic update
- ten recovery codes
- recovery-code replay and cross-user rejection
- batch regeneration invalidates old codes
- password reset without MFA reset does not clear factor
- independent MFA reset
- session lacks MFA assurance
- every `/api/admin/*` route denies password-only/pre-MFA sessions

### 8.5 Refresh

- concurrent requests with one token
- same idempotency key/retry after lost response
- different key on consumed token
- old token outside retry window
- family and session reuse
- session-only vs account-wide revocation policy
- fixed absolute vs sliding expiry behavior
- logout/current/all semantics
- 7-day idle expiry and 30-day limit

### 8.6 Legacy claim

- PENDING/UNDER_REVIEW/APPROVED/REJECTED/EXPIRED transitions
- valid/invalid/missing proof
- independent reviewer
- dual review for privileged legacy account
- claim/appeal concurrency
- email/password not changed after rejected proof
- approved claim still requires verified email and password
- no default password

### 8.7 Admin bootstrap

- unauthorized/wrong-target/expired/replayed/concurrent bootstrap
- two-person approval
- target activation and verified email
- TOTP required before Admin access
- failed bootstrap rollback and audit
- no public registration or default Admin password

### 8.8 Audit and account enumeration

- no secret values in logs/audit
- generic registration/login/recovery responses
- role escalation DTO attempt rejected
- mass assignment rejected
- claim, MFA, role, session, reset, and provider outcomes audited

## 9. Migration preflight design

No SQL or live database is used at this stage.

Future read-only preflight on a verified sanitized snapshot should measure:

1. total and null/invalid existing User fields
2. exact handle duplicate groups
3. NFC/full-casefold canonical collision groups
4. UTS #39 confusable candidates
5. reserved-name candidates
6. existing IDs, timestamps, and foreign-key dependents
7. applied/failed migration metadata
8. invalid indexes/constraints
9. missing and legacy credential/email cohorts
10. UTF-8/display/canonical byte-limit violations

Output must be aggregate and non-PII. Raw handles, emails, passwords, tokens,
and secret values must not be printed.

The migration sequence, after separate approval, should be additive:

1. add nullable identity/status fields
2. compute canonical handles outside PostgreSQL `LOWER()`
3. report and resolve collisions without silent rename/merge
4. add canonical unique constraint
5. add credential, session, role, token, MFA, claim, outbox, and audit models
6. preserve existing IDs/timestamps
7. test clean install and baseline upgrade
8. test backup/restore and forward-fix procedure

Rollback: until auth records are populated, a reviewed down migration may be
tested. After credential/token/role/claim/audit data exist, restoration or a
forward fix is preferred over a destructive rollback.

## 10. Security invariants

- PostgreSQL is authoritative for identity, session revocation, and refresh
  reuse.
- Redis cannot grant or preserve authentication and cannot be fail-open.
- Tokens and secrets are never stored or logged in raw form.
- Password, TOTP, recovery, and refresh values use purpose-specific secret
  handling.
- Public registration assigns USER only.
- Admin routes require role plus confirmed, session-level MFA.
- UI controls are not security boundaries.
- Verification and password reset use separate token records/purposes.
- Legacy proof is independent of public profile knowledge.
- Initial Admin bootstrap is one-time, audited, and cannot create bypass MFA.
- Generic public errors prevent account enumeration.

## 11. UNKNOWN decisions and Gate mapping

The full text of Gates C and D was not visible in the received task; no
claim is made about them beyond this baseline. Items requiring explicit owner
approval include:

| Gate/area        | Unknown or unresolved                                                |
| ---------------- | -------------------------------------------------------------------- |
| A display handle | original spelling vs NFC display representation                      |
| A Unicode        | exact library/runtime versions and upgrade procedure                 |
| A separators     | owner confirmation of repeated separator policy                      |
| B password       | Argon2id cost/profile, password max, common-password screening       |
| B TOTP           | AEAD/KMS/key lifecycle, recovery-code format/digest, reset authority |
| Sessions         | fixed absolute vs sliding 30-day refresh lifetime                    |
| Refresh          | lost-response idempotency, retry window, family/account revocation   |
| Legacy           | evidence classes, reviewer dual control, retention, appeal           |
| Admin            | bootstrap operator/approver, target selection, authorization TTL     |
| Browser          | BFF vs Direct API fallback and deployment topology                   |
| Email            | provider, IDNA/EAI, pending reservation, change behavior             |
| Audit            | retention, access, integrity, deletion                               |
| Gates C/D        | complete text and decisions not visible in this request              |

No recommendation in this document supersedes an approved owner Gate.

## 12. Implementation blockers

Implementation must wait until:

1. owner reviews and approves this consolidated design
2. Gate C and the complete Gate D text are available
3. unresolved items in section 11 are explicitly accepted/rejected
4. a sanitized isolated snapshot and migration preflight are approved
5. test and dependency plans receive separate approval

The only permitted Phase 2.3 deliverable is this design report.
