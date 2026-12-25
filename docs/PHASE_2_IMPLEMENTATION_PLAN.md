# AMIR CHAT — Phase 2 Implementation Plan

**Status:** Planning proposal only — no Phase 2 implementation is authorized by
this document.

## 1. Executive Summary

Phase 1 provides a workable monorepo and API foundation, but it does not
provide an identity or authentication system. The current Prisma schema has
only `User(id, handle, displayName, createdAt, updatedAt)`. NestJS registers an
empty `AuthModule`; its controller and service have no handlers or logic.
Flutter has one home route and a basic Dio factory. Web and Admin have
scaffold pages and clients limited to the health endpoint. The OpenAPI-to-Dart
generator is configured, but its generated Dart client is not present or
integrated.

Phase 2 should build a minimal but complete identity boundary across the
backend and all three clients. PostgreSQL should remain authoritative for user
credentials, sessions, refresh-token rotation, account status, and roles.
Redis can support distributed rate limits and optional short-lived caches, but
must not be the only record of a valid session. Browser refresh credentials
should not be stored in JavaScript-accessible storage; Flutter should use
platform-backed secure storage. Authorization must be enforced by NestJS,
never by hiding client UI.

The owner has provisionally approved handle-or-verified-email login, mandatory
email verification before activation, email-based password recovery, roles
`USER`/`MODERATOR`/`ADMIN`, mandatory MFA for `ADMIN`, secure legacy-account
claim, and a 15-character password minimum. These decisions are reflected as
requirements below. Email-provider operations, deployment topology/BFF choice,
normalization details, token/session values, role capability boundaries, MFA
recovery operations, and migration evidence rules remain gated decisions.

## 2. Current Architecture Audit

The following describes files inspected for this plan; it is not an assumption
that prior documentation is always authoritative.

| Element            | Present in repository                                                                                          | Missing                                                                                                                                                  | Impact on Phase 2                                                                                                   |
| ------------------ | -------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| Monorepo           | pnpm workspace/Turborepo, separate `apps/mobile`, `apps/web`, `apps/admin`, `apps/api`, and shared TS packages | Authentication-specific shared contracts and generated client integration                                                                                | Can extend existing packages rather than creating a parallel monorepo.                                              |
| API bootstrap      | NestJS global `/api` prefix, global `ValidationPipe`, exception filter, Swagger at `/docs`, ConfigModule       | Authentication guards, decorators, strategies, DTOs, auth endpoints, security-specific exception policy                                                  | Existing validation/bootstrap can be extended; no protected route currently exists.                                 |
| Auth module        | `AuthModule`, `AuthController`, and `AuthService` are registered                                               | All business methods and route handlers; token/password/session dependencies                                                                             | Module structure exists only; implementation starts from empty classes.                                             |
| User module        | Empty `UsersController` and `UsersService`                                                                     | Authenticated `me`/profile operations and authorization                                                                                                  | Identity endpoint must be designed and implemented rather than assumed.                                             |
| Database           | PostgreSQL, Prisma 7, a `User` model with unique `handle`, and one initial migration                           | Email identity/verification, account state, credentials, sessions, refresh-token history, roles, MFA, claim, reset/verification tokens, audit events     | Additive schema evolution and data preflight are required; preserve existing IDs, handles, and data.                |
| Prisma setup       | Prisma config reads `DATABASE_URL`; API has Prisma/PostgreSQL adapter                                          | Auth models, migration plan, integration tests against the test DB                                                                                       | Schema and migration must be reviewed before application; not part of this planning task.                           |
| Redis              | `RedisService` connects lazily and exposes `PING`; Redis may be unavailable while API still starts             | Rate-limit policy and auth-specific Redis failure behavior                                                                                               | Sensitive auth actions must not silently bypass distributed rate limits when Redis is down.                         |
| CORS/configuration | CORS reads `CORS_ORIGINS`, defaulting to local Web/Admin origins; API loads `.env`                             | `CORS_ORIGINS` is absent from `.env.example`; credentialed CORS/cookie/CSRF configuration; no deployment domains found                                   | BFF is preferred for study, but final browser design cannot be chosen until actual deployment topology is reviewed. |
| API contracts      | Runtime Swagger from Nest metadata; `docs/openapi.yaml` documents health only                                  | Auth schemas/endpoints, error schemas, reproducible contract synchronization                                                                             | Establish one reviewed source of truth and drift checking before client generation.                                 |
| Shared TypeScript  | `shared-types` contains `HealthResponse`; `api-client` exposes `getHealth()`                                   | Auth request/response types, session/user DTOs, generated or maintained auth client                                                                      | Extend existing health client/contracts; do not create duplicate clients.                                           |
| Flutter            | Riverpod `ProviderScope`, GoRouter home route, basic Dio client using `API_BASE_URL`, home feature structure   | Auth state/repository, login/register UI, interceptor, token persistence, protected route logic, generated API client                                    | Requires feature-level auth architecture and secure-storage dependency selection.                                   |
| Web                | Next.js scaffold, locale switcher, shared API client using `NEXT_PUBLIC_API_URL`                               | Auth UI/state, cookies/session bootstrap, protected layouts, API auth handling                                                                           | Existing pages do not make auth requests; frontend route guards are UX only.                                        |
| Admin              | Separate Next.js scaffold, shared API client, permission descriptor types                                      | Login, session state, backend role enforcement, protected routes                                                                                         | Permission types do not provide authorization. Admin endpoints must be protected server-side.                       |
| Deployment         | Local Compose contains PostgreSQL/Redis; Next configs transpile workspace packages                             | No deployment manifests, production hostnames, reverse-proxy config, Next rewrites/BFF routes, or hosting topology observed                              | Cannot yet assess BFF suitability, cookie same-site boundaries, or production CORS settings.                        |
| Dependencies       | Flutter has Dio/Riverpod; API has Nest, Prisma, Redis, class-validator; Next uses fetch through shared client  | No API JWT/Passport, password-hashing/MFA package, distributed rate-limit integration, Flutter secure-storage package, or frontend auth library observed | Any new dependency requires approval, compatibility review, lockfile update, and tests during implementation.       |
| Security posture   | CORS, validation, exception logging, local secret placeholders                                                 | Authentication, authorization, security headers, rate limiting, log redaction guarantees, production secrets management                                  | Do not expose business/admin operations until backend enforcement and production controls are verified.             |

### Evidence for current state

- `apps/api/src/auth/auth.controller.ts` declares only `@Controller('auth')`;
  `auth.service.ts` is an empty injectable class.
- `apps/api/src/users/users.controller.ts` likewise has no handler methods.
- `apps/api/src/main.ts` configures `/api`, CORS, validation, Swagger bearer
  metadata, and API port. Bearer metadata is not an authentication guard.
- `apps/api/prisma/schema.prisma` contains only the `User` model and no
  relations.
- `apps/mobile/lib/core/router/app_router.dart` has only `/`; the Dio client
  has base URL and timeout settings but no auth interceptor or storage.
- Web/Admin clients call the health client only. Admin permission descriptors
  are types and no authorization enforcement was found.
- The Phase 1 final verification document reports the foundation checks as
  passing. That prior verification is evidence of Phase 1 baseline readiness,
  not a test of Phase 2 behavior.

## 3. Phase 1 Readiness

**Ready as a technical starting point, not ready to expose authentication.**
The API starts, Prisma/PostgreSQL and Redis wiring exist, runtime Swagger and
validation are configured, and the client applications build. The prior final
verification recorded passing API/Web/Admin/Flutter/Prisma/Compose checks and
healthy PostgreSQL/Redis.

Implementation is blocked on operational and policy choices listed in
sections 16–18 and 21, and must establish:

1. A migration preflight for existing users, including handle normalization
   collisions, optional legacy email, and credential-less records.
2. A verified email provider, delivery ownership, and failure/retry behavior.
3. Browser token transport after inspecting production domains and hosting.
4. Session lifetime/revocation, detailed role capabilities, and Admin MFA
   enrollment/recovery/provisioning operations.
5. Approved dependencies and secret/key management for password hashing,
   tokens, MFA encryption, rate limiting, email, and Flutter secure storage.

No Phase 2 implementation, migration, or dependency installation has been
performed for this plan.

## 4. Phase 2 Scope

### Included as approved scope; operational details remain gated

- Registration with `handle`, `email`, and `password`; email verification is
  mandatory before `ACTIVE` status or any authenticated session.
- Login by handle or verified email; an unverified email cannot be used to log
  in. No session is issued while the account is pending verification.
- Current-user lookup, logout, current-device session revocation, and logout
  from all sessions.
- Short-lived access credentials and rotating, revocable refresh sessions.
- Identity fields, explicit account state, and preserved legacy-user data.
- Password hashing and change, plus email-based recovery using a verified
  address only after an operational email provider is selected and tested.
- Backend authorization for `USER`, `MODERATOR`, and `ADMIN`; public
  registration always assigns `USER`.
- Mandatory MFA for every `ADMIN` before access to administrative functions.
- A secure claim flow for legacy users; if trusted ownership proof is
  unavailable, the flow stops for manual support review.
- Flutter, Web, and Admin authentication/session integration.
- Abuse protection, security-focused tests, OpenAPI/client updates, and
  documentation.

### Explicitly excluded

- Social/OAuth login, phone OTP as an authentication factor, MFA for
  `MODERATOR`, passkeys unless later selected as the Admin MFA mechanism,
  account merging, multi-tenant identity, organization/family roles,
  sophisticated permissions, payment/wallet behavior, social product
  features, LiveKit, and production identity-provider integration.
- Public Admin account registration or user-controlled privilege elevation.

### Approved identity requirements and remaining normalization decisions

Registration requires handle, email, and password. Both handle and verified
email are accepted as login identifiers; email is not eligible until
`emailVerifiedAt` is set and account status is `ACTIVE`. The current schema
does not contain email fields or verification state.

The proposed normalization is trim + NFC normalization + lowercase canonical
handle stored separately from its display spelling, with a unique
`handleNormalized` key. Email is trimmed, domain-normalized through IDNA, and
case-folded into a unique nullable `emailNormalized`; a verified timestamp is
required before it is usable for login or recovery. Unicode local-part and
handle policy, allowed characters, length limits, and collision resolution
must be approved before migration. Never silently change an existing handle.

New registrations begin `PENDING_VERIFICATION`, receive a purpose-specific
email-verification link, and receive no authenticated session until successful
verification changes them to `ACTIVE`. If email delivery fails, the account
remains pending and the system must not claim delivery or activate it. Existing
legacy accounts with no proven email must enter the claim workflow, not be
given an email or credential by assumption.

## 5. Database Design Proposal

The following is a proposal only. It does not modify
`apps/api/prisma/schema.prisma` and does not create a migration.

### 5.1 Evolve `User` additively

Preserve existing `id`, `handle`, `displayName`, `createdAt`, and `updatedAt`.
Do not drop or rename fields. New accounts require email; legacy rows may have
no email. Proposed additions:

| Field              | Type proposal                                                                            | Constraints / notes                                                                                  |
| ------------------ | ---------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| `email`            | nullable `String`                                                                        | Original/display form. Nullable for existing legacy users; required by new-registration DTO.         |
| `emailNormalized`  | nullable `String`                                                                        | Canonical lookup value; unique when non-null. Needed to detect duplicates after normalization.       |
| `emailVerifiedAt`  | nullable `DateTime`                                                                      | Null until successful one-time verification. Email login/recovery requires non-null.                 |
| `status`           | Enum: `PENDING_VERIFICATION`, `ACTIVE`, `SUSPENDED`, `DISABLED`, `LEGACY_CLAIM_REQUIRED` | New accounts start pending. Existing accounts must be marked claim-required, not silently activated. |
| `handleNormalized` | `String`                                                                                 | Canonical lookup value with unique index; existing collisions require reviewed resolution.           |
| `avatarUrl`        | nullable `String`                                                                        | Optional URL/reference only; not needed for identity and may be deferred.                            |
| `updatedAt`        | existing `DateTime`                                                                      | Preserve current field and update behavior.                                                          |

`handle` remains the user-facing value; uniqueness should be enforced using a
consistent policy. Proposed initial policy: trim whitespace, NFC-normalize,
case-fold to a canonical value in `handleNormalized`, preserve `handle` for
display, and enforce uniqueness on the normalized column. Email is trimmed;
the domain is IDNA-normalized/lowercased; store a case-folded canonical
`emailNormalized` with a unique constraint. Do not apply provider-specific
rewrites such as removing dots or plus tags. These policies, allowed Unicode
and characters, and maximum lengths must be approved and collision-checked
before migration. Never silently rename an existing handle/email. Only
verified email is an eligible login/recovery identifier.

### 5.2 `UserCredential`

One-to-one authentication credential record, separated from public identity.

| Field                    | Type proposal             | Purpose / constraints                                                    |
| ------------------------ | ------------------------- | ------------------------------------------------------------------------ |
| `id`                     | `String` (`cuid` or UUID) | Primary key.                                                             |
| `userId`                 | `String`                  | Required unique FK to `User.id`; one local password credential per user. |
| `passwordHash`           | `String`                  | Argon2id encoded hash including salt/parameters; never raw password.     |
| `passwordChangedAt`      | `DateTime`                | Security event and session invalidation decisions.                       |
| `createdAt`, `updatedAt` | `DateTime`                | Audit timestamps.                                                        |

Use a unique index on `userId`; FK delete behavior should be `Cascade` only
after a deliberate account-deletion policy exists. Until then, prefer
restrict/soft-disable behavior and avoid deleting user identity as an auth
operation. Legacy users may have no credential; they cannot authenticate until
a secure claim/setup workflow is approved.

### 5.3 `AuthSession` and `RefreshToken`

Separate a device/session from the successive refresh-token values so rotation
and reuse can be detected.

**AuthSession** proposed fields:

- `id`: primary key and session identifier (`sid` claim).
- `userId`: required FK and index.
- `createdAt`, `lastUsedAt`, `idleExpiresAt`, `absoluteExpiresAt`.
- `revokedAt`, nullable `revokeReason`.
- Optional low-sensitivity device label/platform and a bounded/truncated user
  agent; do not treat these as device identity proof.

**RefreshToken** proposed fields:

- `id`: primary key.
- `sessionId`: FK to `AuthSession`, indexed.
- `tokenHash`: unique digest of a high-entropy opaque token; raw token is only
  returned once to its client and never stored/logged.
- `issuedAt`, `expiresAt`, nullable `consumedAt`, `revokedAt`.
- `replacedByTokenId`: nullable self-FK/unique relation to the successor.

Rotation must transactionally consume exactly one current token and insert its
successor. Reuse of a consumed token revokes the whole session/family and
requires reauthentication. Serialize concurrent refresh attempts for one token
using a database transaction/row lock or equivalent compare-and-swap. Add
indexes on `sessionId`, token digest, active session lookup by `userId`, and
expiry/revocation fields as query patterns require. Delete/retention policy for
old token rows must preserve enough history to detect reuse until the session
family expires.

PostgreSQL is authoritative for sessions and revocation. Redis may enforce
distributed rate limits and cache carefully bounded data; do not accept a
session solely because a Redis key exists.

### 5.4 Roles

The approved roles are `USER`, `MODERATOR`, and `ADMIN`; do not add
`SUPER_ADMIN`. Store them in a server-controlled `Role`/`UserRole` relation
unless a reviewed enum implementation better fits Prisma and role assignment.

- `Role`: `id`, unique stable `code`, display label, created timestamp.
- `UserRole`: `userId`, `roleId`, optional `assignedByUserId`, `createdAt`;
  unique `(userId, roleId)`, indexes for both FKs.
- `UserRole` assignment must be audited. Public registration always receives
  only `USER`. A user cannot set or raise their own role through any DTO.
- No authenticated role, including `ADMIN`, may self-assign or promote another
  account by default. Role changes use a restricted, owner-approved
  provisioning procedure with independent audit evidence; whether a specific
  existing Admin may assign `MODERATOR` is an operational policy requiring
  approval.

Do not add a `Permission` table yet. Use a fixed role matrix in section 9 and
deny unspecified capabilities by default. The matrix grants only identity and
security capabilities defined here; product-domain moderation/admin actions
remain undefined until their features and policies are specified.

### 5.5 Purpose-specific email tokens

Email verification and password recovery are separate operations and must use
different tables/token purposes, secrets, endpoints, and validation rules.
Both records store only a digest of a cryptographically random token:

- `EmailVerificationToken`: `id`, `userId` FK, unique `tokenHash`,
  `createdAt`, `expiresAt`, nullable `usedAt`; index by `userId` and expiry.
- `PasswordResetToken`: same one-time fields, a separate table and independent
  token digest. Successful reset consumes the token and invalidates every
  active session for the user.
- Issuance invalidates prior outstanding tokens of the same purpose/user.
  Consumption must be atomic, expiry-checked, one-use, and race-safe.
- Proposed expiry windows (for owner/security approval): verification 24
  hours; password reset 30 minutes. Rate-limit resend and do not expose
  whether an account/email exists.
- Do not create recovery tokens unless the email is verified and the selected
  provider is operational. A provider failure must not be reported as a
  successful send.
- Registration should atomically create a durable outbox event with the
  pending account and verification-token digest. Because the raw token is
  needed to construct the link, if it must pass through an outbox, protect the
  short-lived payload with authenticated encryption and an external key,
  restrict worker access, erase it after delivery/expiry, and never write it to
  logs. Alternatively, design a delivery mechanism that avoids persisting the
  raw token. Record provider acceptance/failure distinctly from merely
  enqueueing a request; the user-facing result must not claim delivery before
  the provider accepts the message.

Cascade policy: tokens and sessions may be deleted with a hard-deleted user
only under an approved retention policy. The preferred Phase 2 account action
is status-based disablement; preserve auditability and user IDs.

### 5.6 Admin MFA configuration and recovery

Proposed data:

- `MfaFactor`: `id`, `userId` FK, factor type, encrypted TOTP secret (never
  plaintext), encryption key version, `confirmedAt`, `disabledAt`,
  `lastAcceptedStep` for replay resistance, `createdAt`, and unique active
  factor constraint per user/type.
- `MfaRecoveryCode`: `id`, `userId` FK, unique code digest, `createdAt`,
  nullable `usedAt`; each code can be consumed once only.
- Encrypt factor secrets with authenticated encryption and a key held outside
  the database (KMS/secret manager); store key version for rotation. Database
  compromise alone must not reveal active seeds.
- Generate recovery codes only after factor confirmation; display raw codes
  once and persist only salted/slow hashes suitable for low-entropy recovery
  codes. Invalidate old recovery codes when regenerating.
- Admin MFA reset must require a separately verified recovery process (e.g.
  support/owner-approved identity proof and independent operator approval),
  revoke all sessions, disable the old factor, and force fresh enrollment.
  Email password recovery alone is not sufficient proof to remove Admin MFA.
- Audit enrollment, confirmation, failed challenges, recovery-code use,
  disable/reset, and administrative recovery. Never log seed, OTP, or recovery
  code values.

### 5.7 Legacy account claim and security audit events

**Legacy claim proposal:** add a `LegacyClaim`/`AccountClaim` record containing
`id`, `userId` FK, state, purpose-bound `proofTokenHash` or evidence reference,
`createdAt`, `expiresAt`, `consumedAt`, and audit metadata. Never store raw
claim tokens or unnecessary identity documents. Enforce at most one active
claim per legacy user and atomically consume it to prevent concurrent takeover.
Only after trusted ownership evidence succeeds may the user bind a verified
email, set a new password, transition to `ACTIVE`, and receive a session.
If available records provide no reliable proof channel, stop automated claim
and route to documented manual support review. Never bind a newly supplied
email to an old account without proof.

**`AuthAuditEvent` proposal:** append-oriented record with event ID, event
type, occurred time, optional actor/target user IDs, session ID, request
correlation ID, coarse IP representation/retention-limited metadata, and
allowlisted non-secret details. Index by target/user and time. Record
registration/verification outcomes, claim transitions, role changes, login
failure aggregates, password reset, session revocation, MFA activation/failure/
recovery. Never include passwords, tokens, OTPs, MFA seeds, full cookies, or
unfiltered request bodies. Define retention/access policy and restrict
modification/deletion to controlled retention jobs.

### 5.8 Safe migration approach

1. Back up and inspect existing `User` row count, handle duplicates under the
   proposed normalization, null/invalid values, and any dependent records
   before migration. The current schema shows no relations, but never assume
   the production database is empty.
2. Add nullable email/normalized fields and new tables first; preserve all
   existing User IDs, handles, and other data.
3. Keep legacy users without email in a non-active claim-required state.
   Never fabricate an email, verification timestamp, or password.
4. Backfill normalized handles and any verified historical email only from
   trusted evidence. Report collisions and require owner-approved resolution;
   never silently rename or merge accounts.
5. Add unique constraints/indexes after preflight. Use expand/contract if
   required by the actual deployment.
6. Existing users without reliable ownership proof enter manual support
   review; never bypass claim checks or allow unproven email binding.
7. Test forward migration, application compatibility, and backup/restore on a
   disposable database before production. This plan itself does not run any
   migration.

## 6. API Design

All proposed routes use the existing `/api` prefix. Response/error schemas
should be explicit in Nest DTOs and OpenAPI. These are proposals, not existing
endpoints.

| Method / path                             | Authentication                                          | Request / response proposal                                                                                                                                                                                                                                 | Validation and errors                                                                                                                                                                                                                                                               |
| ----------------------------------------- | ------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /api/auth/register`                 | Public, rate-limited                                    | `RegisterDto`: `handle`, `email`, `password`, `displayName`. Create `PENDING_VERIFICATION`; issue verification email through an approved provider; never return an authenticated session.                                                                   | Strict DTO, normalized uniqueness, 15–256 Unicode code points and at most 1024 UTF-8 bytes for password (whichever limit is reached first); neutral response for duplicate email/handle to reduce enumeration; provider failure leaves account pending and must not claim delivery. |
| `POST /api/auth/verify-email`             | Public, token-required, rate-limited                    | Purpose-specific email-verification token. Consume once and transition eligible account to `ACTIVE`; only then may a session be created.                                                                                                                    | Expired/replayed/wrong-purpose token fails safely; `400/401` generic invalid token; no session before successful verification.                                                                                                                                                      |
| `POST /api/auth/verification/resend`      | Public, rate-limited                                    | Email input; resend only for eligible pending account. Return a generic response that does not identify account state.                                                                                                                                      | No claim that mail was sent if provider fails; retain pending state and record delivery failure safely.                                                                                                                                                                             |
| `POST /api/auth/login`                    | Public, rate-limited                                    | `LoginDto`: identifier (handle or email) and password; response access token plus expiry and minimal user/session info only for `ACTIVE` verified user. Refresh credential transport depends on approved browser architecture; mobile receives it over TLS. | Same generic credentials/state response for unknown, wrong-password, pending, disabled, or unverified-email cases; apply account and MFA policy; `401`, `429`, or controlled `503` if required abuse control is unavailable.                                                        |
| `POST /api/auth/refresh`                  | Refresh credential required                             | Browser sends refresh cookie; mobile sends refresh token in a protected request body. Return new access token; rotate refresh token in the same transaction, using cookie for browser or body for mobile.                                                   | One-time rotation, expiry, session status, reuse detection. `401` invalid/expired/reused; `429`; do not log token values.                                                                                                                                                           |
| `POST /api/auth/logout`                   | Current access/session or valid refresh credential      | Revoke current session and token family; clear browser cookie.                                                                                                                                                                                              | Idempotent response; `204` or `200`; safe behavior for already revoked session.                                                                                                                                                                                                     |
| `POST /api/auth/logout-all`               | Authenticated; step-up policy to be approved            | Revoke all active sessions for the current user, optionally retaining the calling session only if product decision requires it.                                                                                                                             | `204`; require recent authentication/password confirmation for sensitive policy if approved.                                                                                                                                                                                        |
| `GET /api/auth/me`                        | Authenticated                                           | Minimal user ID, handle, display name, status, and server-derived roles; never credential/token fields.                                                                                                                                                     | `401` unauthenticated; status policy enforced centrally.                                                                                                                                                                                                                            |
| `GET /api/auth/sessions`                  | Authenticated                                           | List active sessions for current user, with current-session marker, created/last used, bounded device label.                                                                                                                                                | No raw token or sensitive fingerprint.                                                                                                                                                                                                                                              |
| `DELETE /api/auth/sessions/:sessionId`    | Authenticated, owns session                             | Revoke one other/current session; cookie clearing if current browser session.                                                                                                                                                                               | `404` for non-owned/nonexistent session to avoid cross-user disclosure, or consistent `204`; choose one convention.                                                                                                                                                                 |
| `POST /api/auth/change-password`          | Authenticated; recent password verification             | Current and new password DTO.                                                                                                                                                                                                                               | Validate new password; revoke other sessions and rotate/revoke current session according to approved policy; `400/401/204`.                                                                                                                                                         |
| `POST /api/auth/forgot-password`          | Public, rate-limited                                    | Verified email only. Always return neutral `202` for existing/non-existing addresses if request has been accepted for processing.                                                                                                                           | Provider failure must not be presented as a successful send; log safe delivery failure and return controlled retryable failure if synchronous delivery is part of the contract. Do not reveal account existence.                                                                    |
| `POST /api/auth/reset-password`           | Public, reset-token-required, rate-limited              | Reset token and new password; use separate `PasswordResetToken` table/purpose.                                                                                                                                                                              | Hashed random token, expiry, one-use atomic consumption; replay/expiry fails; revoke all sessions on success; provider is not called by this endpoint.                                                                                                                              |
| `POST /api/auth/claim/verify`             | Public, claim-proof-required, rate-limited              | Legacy account reference and trusted proof issued through an approved evidence channel; never accept a new email as proof.                                                                                                                                  | Valid proof moves claim to restricted completion state; invalid/missing proof returns generic failure; if no trustworthy automated evidence exists, require manual support review.                                                                                                  |
| `POST /api/auth/claim/complete`           | Claim-completion challenge, one-time                    | Verified email challenge plus new password; atomically bind verified email, set credential, activate only after all claim proof and email verification succeed.                                                                                             | Enforce single active claim, race-safe consumption, preserve User ID/handle; no session before proof and verified email.                                                                                                                                                            |
| `POST /api/auth/admin/mfa/enroll`         | Admin identity plus restricted enrollment challenge     | Begin factor enrollment; return provisioning data only over protected channel.                                                                                                                                                                              | Do not grant admin capability before enrollment confirmation; encrypt pending secret; rate-limit and audit.                                                                                                                                                                         |
| `POST /api/auth/admin/mfa/confirm`        | Restricted enrollment challenge                         | TOTP proof to confirm setup; on success issue recovery codes once and mark factor active.                                                                                                                                                                   | Validate time step and prevent replay; no full admin session until successful confirmation.                                                                                                                                                                                         |
| `POST /api/auth/admin/mfa/challenge`      | Password-authenticated, pre-auth challenge              | Verify TOTP or one unused recovery code after password check.                                                                                                                                                                                               | Issue full session only after MFA; brute-force limit; recovery code consumed once and audited.                                                                                                                                                                                      |
| `POST /api/auth/admin/mfa/recovery-codes` | Admin session with recent password + MFA                | Replace recovery codes; show new raw codes once.                                                                                                                                                                                                            | Invalidate old codes atomically and audit.                                                                                                                                                                                                                                          |
| `POST /api/auth/admin/mfa/reset-request`  | Restricted recovery workflow                            | Initiate support/owner-approved recovery; not an email-only self-service reset.                                                                                                                                                                             | Independently verify account ownership, revoke sessions, disable old factor, and force reenrollment; exact operator controls pending approval.                                                                                                                                      |
| `POST /api/admin/...` role operations     | Admin guard, active MFA assurance, explicit role policy | No public role mutation route. Use an owner-approved controlled provisioning process; any eventual endpoint must be separately authorized.                                                                                                                  | Every privileged route requires server-side role guard, completed MFA and audit event. Registration/claim never accepts role input.                                                                                                                                                 |

### API conventions

- Use one generic login error for unknown identifier, wrong password, and
  credential-less account. Return a separate state only after valid
  credentials if product requires it.
- Use a common error envelope with stable machine code, safe message, request
  correlation ID, and validation details that do not echo secrets.
- Never return password hashes, token hashes, reset tokens, or signing secrets.
- DTOs use the already configured global validation pipe; add length, format,
  normalization, and forbid-unknown-field rules.
- Apply rate limits to registration, login, refresh, reset issuance/consumption,
  and verification. Use `Retry-After` where appropriate.

### OpenAPI and client generation

The current `docs/openapi.yaml` has health only; runtime Swagger is generated
from Nest controller metadata, while the Dart generator consumes YAML. Avoid
maintaining two manually divergent contracts:

1. Extend Nest DTO/controller Swagger metadata as auth endpoints are approved.
2. Define a repeatable export of the runtime OpenAPI schema into the checked-in
   OpenAPI artifact (JSON/YAML).
3. In CI, regenerate and diff/fail on drift; review auth error and cookie
   security schemes explicitly.
4. Generate Dart Dio client from the reviewed spec; inspect generated output
   before integrating it with existing Dio/Riverpod repositories.
5. Extend `packages/shared-types` and `packages/api-client` only where they are
   appropriate for Web/Admin. Do not make Flutter depend on TypeScript.
6. Add contract tests asserting routes and response schemas match the spec.

The code-first export strategy is recommended because Nest runtime Swagger is
already code-first; owner approval is required if the team prefers OpenAPI-first
instead.

## 7. Authentication Flow

### Registration

1. Validate handle, email, display name, and password. Normalize handle/email
   by the approved canonicalization rules; only verified email is login
   eligible.
2. Apply distributed IP and normalized-handle/email abuse controls before
   expensive password hashing.
3. Enforce the approved password rule: minimum 15 Unicode code points;
   support passphrases; maximum 256 code points and 1024 UTF-8 bytes, whichever
   is reached first; reject oversized input without truncation. No arbitrary
   uppercase/digit/symbol composition rules. Screen against common/compromised
   passwords using an approved local dataset or privacy-preserving method; do
   not send plaintext passwords to an unapproved third party.
4. Hash with Argon2id; never persist or log the submitted password.
5. In one transaction create `User(status=PENDING_VERIFICATION)`,
   `UserCredential`, `USER` role, purpose-specific `EmailVerificationToken`
   digest, and a durable mail-outbox request. Unique constraints prevent
   concurrent duplicate normalized handle/email registration.
6. Deliver through the selected provider/outbox worker. A duplicate request
   must not disclose whether the handle/email already exists. If delivery
   fails, retain pending state, expose no session, record safe failure, and
   provide a rate-limited retry path. Do not return wording that claims email
   delivery succeeded unless provider acceptance is confirmed.
7. Verification consumes the verification token atomically. Only after valid,
   unexpired, unused token and matching account state does the system set
   `emailVerifiedAt`, transition to `ACTIVE`, and allow login/session creation.

### Login

1. Classify input as handle or email; apply the corresponding canonical
   normalization and IP plus normalized-identifier rate limits.
2. Resolve handle directly, or resolve `emailNormalized` only when
   `emailVerifiedAt` is non-null.
3. Look up credential and account status. For missing users, perform a
   bounded dummy password-hash verification to reduce obvious timing
   differences; benchmark and protect against excessive CPU use.
4. Use Argon2id verify; return one generic invalid-credentials result for
   missing account, wrong password, pending/unverified, disabled, or
   suspended account. Do not distinguish an unverified email from an unknown
   email.
5. If the account has `ADMIN`, require a password-authenticated MFA challenge.
   Issue only a short-lived, narrowly scoped pre-auth challenge; it must not
   authorize `/api/admin/*` or ordinary full-session operations. No full Admin
   session/access token is issued until MFA succeeds.
6. For active users without mandatory MFA pending, create session and first
   refresh-token record transactionally and issue credentials using
   client-appropriate transport.
7. Record security event metadata without password/token/MFA values.

### Protected request

1. Verify signature, issuer, audience, expiry, allowed algorithm, and required
   claims.
2. Load active session by `sid`; reject revoked/expired sessions.
3. Resolve current account status and roles server-side; do not trust role
   claims alone. For Admin routes require completed MFA assurance for that
   active session and the configured recent-MFA age for sensitive actions.
4. Execute handler only after authentication, role, and MFA-assurance guards
   pass. Deny by default; explicitly mark public routes.

### Logout and reset

Logout revokes the session and refresh-token family in PostgreSQL and clears
browser cookies. Password reset/change invalidates outstanding reset tokens
and revokes affected sessions. Audit events record action type, user/session
IDs where known, timestamp, and coarse request context—not secrets.

### Legacy account claim

1. Identify a candidate legacy account by its existing User ID/handle without
   treating knowledge of a public handle as ownership proof.
2. Request a proof challenge through a trusted channel/evidence method
   approved for that account's actual historical data. Do not send proof to a
   newly supplied, unverified email.
3. Verify proof server-side, expire/consume it once, rate-limit attempts, and
   serialize concurrent claims for the same User ID.
4. If there is no reliable automated evidence, halt and create a manual
   support-review case; support must follow an independently approved,
   auditable process. No bypass or default password.
5. After successful proof, collect and separately verify a new email, set a
   new password, preserve original User ID/handle and related data, mark
   email verified and account active only when policy is satisfied, and create
   a session only after successful completion. Admin-role legacy accounts
   still require mandatory MFA before any administrative access.
6. Audit each transition without retaining raw proof, email token, or password.

## 8. Token & Session Lifecycle

### Access token proposal

- Signed JWT, short-lived; provisional recommendation: **10 minutes**.
- Include only `iss`, `aud`, `sub` (User ID), `sid` (session ID), `jti`,
  `iat`, `exp`, and minimal non-sensitive claims. Do not put email, phone,
  password state, or durable role authorization in the token.
- Validate a fixed allowed algorithm and issuer/audience; reject `none`,
  algorithm confusion, missing claims, wrong audience, and expired tokens.
- Recommend asymmetric signing (e.g. RS256) with private signing key in a
  secrets manager and public verification key available to API instances.
  Current dependencies/configuration do not implement this. Key rotation and
  key IDs (`kid`) must be designed before deployment.
- With Direct API, access token is held in memory in browser/mobile and sent
  as Bearer; do not persist it in localStorage or logs. With BFF, the browser
  holds only the opaque BFF session cookie and the BFF manages upstream access
  credentials server-side.
- Admin session/token authorization must indicate and validate completed MFA
  assurance; a pre-auth MFA challenge is a different audience/scope and cannot
  be substituted for an access token accepted by admin guards.

### Refresh credential proposal

- Opaque cryptographically random token with at least 256 bits of entropy;
  database stores only its SHA-256 digest and metadata.
- One logical `AuthSession` per device/browser and a chain of
  `RefreshToken` records per rotation.
- Provisional lifetime proposal: browser idle expiry 7 days and absolute expiry
  30 days; mobile idle expiry 30 days and absolute expiry 90 days. These values
  require owner/security review and may be reduced by risk policy.
- Refresh rotates on every successful use: old token consumed, successor
  inserted, response returned once. Refresh retries must be concurrency-safe;
  a consumed token used again triggers session-family revocation and security
  event.
- PostgreSQL is source of truth. Revocation and token-chain updates are
  transactional. Redis may store rate limits and short-lived non-authoritative
  acceleration data only.

### Logout and revocation semantics

- Current-device logout revokes its `AuthSession` and all descendant refresh
  credentials.
- Logout-all revokes all sessions owned by the account.
- Recommended initial behavior checks session status from PostgreSQL on
  authenticated requests for immediate revocation semantics. This is simpler
  to reason about than a stale Redis allow-cache but adds a DB lookup; measure
  before introducing cache. If owner chooses stateless access validation
  instead, document that access can remain usable until its short expiry.
- Reuse detection revokes that device session; owner must choose whether to
  revoke all account sessions as a higher-severity response.
- In Flutter, refresh once on eligible `401`, serialize concurrent refreshes
  (single-flight), retry the original request once, and clear session/route to
  login on failure. Never retry refresh recursively.
- For browser apps, evaluate Next.js BFF first. If selected, browser holds only
  an opaque HttpOnly BFF session cookie; BFF stores/forwards credentials
  server-side and authenticates to Nest API. Do not put an upstream refresh
  token in client JavaScript. If the deployment review finds BFF unsuitable,
  use direct API refresh cookies with explicit CSRF protection, exact
  credentialed CORS, and reviewed SameSite/domain settings. Final choice is
  blocked on deployment topology.

### Client storage

| Client  | Access credential                                                       | Refresh/session credential                                                                                                            | CSRF/session notes                                                                                                                |
| ------- | ----------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| Flutter | Memory only                                                             | Platform secure storage via an approved package such as `flutter_secure_storage`; dependency not currently present                    | Use HTTPS in production; clear secure storage on logout/account switch; avoid logs/backups where platform configuration allows.   |
| Web     | Direct API: memory only. BFF: held server-side by the BFF.              | Direct API: `HttpOnly; Secure` cookie. BFF: upstream credential held server-side; browser receives only an opaque BFF session cookie. | Apply CSRF defenses and exact Origin checks for cookie-authenticated mutations. Never use localStorage/sessionStorage for tokens. |
| Admin   | Same transport distinction as Web; Admin API still enforces role + MFA. | Isolate BFF/direct-API cookie name, path, host, or session as deployment review requires.                                             | Keep Admin origin/CSRF rules explicit; UI role checks are not enforcement. Require mandatory MFA before any Admin function.       |

For browser cookies, if frontend and API are cross-site rather than same-site,
`SameSite=None; Secure` may be required and materially increases CSRF
requirements. Confirm deployment domains before choosing cookie attributes.
Alternative: a Next.js Backend-for-Frontend can keep tokens server-side and
proxy API calls, at the cost of added server routes/session plumbing.

## 9. Authorization Design

Authentication answers “who presented valid credentials?” Authorization
answers “may that authenticated identity perform this operation?” They are
separate decisions.

### Proposed roles

- `USER`: normal registered account.
- `MODERATOR`: moderation capabilities only after product actions and scope
  have been defined.
- `ADMIN`: approved administrative capabilities only after an explicit
  capability matrix and mandatory MFA.

Do not add `SUPER_ADMIN`. Begin with these three server-controlled roles and
deny-by-default guards. Do not add a generic permission engine/table until
concrete operations need finer-grained resource permissions.

### Role capability matrix

| Capability                                    | USER  | MODERATOR                                                                | ADMIN                                                                       |
| --------------------------------------------- | ----- | ------------------------------------------------------------------------ | --------------------------------------------------------------------------- |
| Authenticate as active, verified account      | Yes   | Yes                                                                      | Yes, only after mandatory MFA is completed                                  |
| Manage own approved identity/session settings | Yes   | Yes                                                                      | Yes                                                                         |
| Access moderation tooling                     | No    | Only explicitly defined moderation actions when implemented and assigned | Only if a documented admin operation separately requires it                 |
| Access Admin application/API operations       | No    | No, unless a specific non-admin moderation route is documented           | Yes, only for approved operational capabilities and with completed MFA      |
| Assign/change roles                           | No    | No                                                                       | Not by virtue of role alone; controlled owner-approved provisioning process |
| Grant self additional privileges              | Never | Never                                                                    | Never                                                                       |
| Unspecified product-domain operation          | Deny  | Deny                                                                     | Deny until explicitly defined                                               |

This matrix intentionally does not invent moderation powers, user sanctions,
financial capabilities, or product operations that do not yet exist. Before
implementing a moderator/admin endpoint, document the exact operation, object
scope, approval/appeal requirements, and audit event. The owner/security
operator assigns roles through a restricted, auditable provisioning procedure;
who may operate it and whether Admins can nominate Moderators remain pending
operational approval.

### Enforcement requirements

- NestJS authentication guard validates access token and active session.
- Authorization guard loads current roles server-side and checks every
  protected handler. Missing role metadata means protected-by-default policy
  must be made explicit; public routes require explicit public metadata.
- Every `/api/admin/*` route requires `ADMIN` and completed MFA assurance.
  Moderator routes, if introduced, require `MODERATOR` and must not inherit
  Admin access.
- Never accept `role`, `isAdmin`, or user ID as authority from request bodies,
  query strings, or client state.
- Admin routes are protected even if Admin frontend hides pages/buttons.
- Do not allow registration, email verification, password reset, or legacy
  claim to assign roles. Role changes use a controlled, auditable
  owner-approved provisioning procedure.
- Ensure session/user status changes take effect according to the agreed
  revocation semantics.
- Reject Admin use while MFA is absent, pending, disabled, or not confirmed;
  enforce this at both authentication completion and every protected Admin
  request.

## 10. Security Architecture

| Threat                                 | Risk                                                          | Mitigation                                                                                                                                                       | Implementation phase    |
| -------------------------------------- | ------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| Password database disclosure           | Offline password cracking and account takeover                | Argon2id with unique salt/parameters, benchmarked cost, optional rehash-on-login; 15-character minimum; never store plaintext                                    | 2.2                     |
| Credential stuffing/brute force        | Account takeover and resource exhaustion                      | Distributed IP + normalized-identity throttling, progressive cooldown/challenge policy, generic login errors, alerts                                             | 2.4                     |
| Account enumeration                    | Identify registered contact/account and target users          | Generic login/recovery responses; carefully designed registration conflict response; normalize timing and rate-limit                                             | 2.2–2.4                 |
| Refresh-token theft/replay             | Persistent session takeover                                   | Opaque high-entropy token, digest-only DB storage, rotation, single-use consumption, reuse detection and session-family revocation                               | 2.3                     |
| Access-token theft                     | Unauthorized API requests during token lifetime               | Short expiry, memory-only storage for direct clients, server-side storage behind BFF, HTTPS, no token logs, session status check, admin reauthentication policy  | 2.3–2.4                 |
| JWT signing-key leak                   | Forged access tokens across users                             | Private key in secret manager/KMS, asymmetric signing, strict algorithm/issuer/audience, key rotation and `kid`; no key in Git/client                            | 2.3 / deployment gate   |
| Cookie CSRF                            | Browser session actions triggered cross-site                  | SameSite policy, exact Origin validation, anti-CSRF token/header for cookie-authenticated mutations, credentialed CORS allowlist                                 | 2.5–2.6                 |
| Browser XSS/token exfiltration         | Account takeover                                              | No refresh token in localStorage; direct-API access token memory-only or BFF upstream credentials server-side; CSP/security headers and output encoding reviewed | 2.6                     |
| SQL/ORM injection or unsafe queries    | Data exposure/modification                                    | Prisma parameterized operations; avoid raw SQL interpolation; validate inputs and authorize object ownership                                                     | 2.2–2.4                 |
| Privilege escalation / mass assignment | User becomes admin or changes protected identity              | DTO allowlists, server-assigned roles, RBAC guard on every route, explicit role mutation audit                                                                   | 2.4                     |
| Reset/verification token abuse         | Account takeover                                              | Purpose-bound hashed tokens, short expiry, one-time transaction, throttling, verified destination, revoke sessions after reset                                   | 2.4                     |
| Sensitive data in logs/errors          | Password/token disclosure and privacy incident                | Redaction tests; never log auth DTOs, cookies, headers, token/password fields; safe error envelope; restrict stack exposure                                      | 2.2–2.4                 |
| Redis outage bypasses throttles        | Abuse control becomes ineffective                             | Do not silently disable auth throttling; fail closed with controlled `503` or use an explicitly approved alternate limiter; alarm and document                   | 2.4                     |
| Admin account compromise               | High-impact data/operations compromise                        | No public admin registration; mandatory MFA; server-side role/MFA enforcement; least privilege; audited provisioning and recovery; step-up for sensitive actions | 2.4–2.6 and launch gate |
| Insecure CORS assumptions              | Cross-origin misuse or false belief in protection             | Exact origin allowlist; never use CORS as auth; configure credentials only for approved origins and pair cookies with CSRF                                       | 2.4–2.6                 |
| Legacy migration collision/data loss   | Users locked out or identity reassigned                       | Preflight/backups, preserve IDs/handles, collision report, additive migration, owner-approved resolution, restore rehearsal                                      | 2.1                     |
| Legacy account takeover                | Attacker binds own email/password to an old account           | Trusted proof of ownership before binding; one-time claim; no default password; manual support review if proof unavailable; concurrency-safe claim               | 2.1–2.2 / 2.7           |
| Email provider failure                 | Pending accounts/recovery unavailable or false delivery claim | Durable outbox/retry, truthful provider status, pending remains pending, no session; provider integration test and monitored failure handling                    | 2.1–2.2 / 2.7           |
| MFA factor theft/reset abuse           | Admin takeover or lockout                                     | Encrypt TOTP seed outside DB key boundary; one-use hashed recovery codes; independent reset proof, revoke sessions, audit every factor event                     | 2.4–2.6                 |

Password policy: minimum 15 Unicode code points; support at least 64 and
longer passphrases; maximum 256 Unicode code points and 1024 UTF-8 bytes,
whichever is reached first. Enforce the limit before hash work and reject,
never silently truncate. Avoid arbitrary composition rules. Screen against
common/compromised passwords using an approved local dataset or
privacy-preserving service; do not transmit plaintext passwords to a
third-party checker unless separately approved. The selected Argon2id
parameters must be benchmarked to bound CPU/memory denial-of-service risk.
Do not expose password validity details that aid account discovery.

### Admin MFA design

MFA is mandatory for `ADMIN`; it is not mandatory for `MODERATOR` under the
current decision. The factor mechanism is not yet a final dependency choice:

| Option                            | Benefits                                                          | Trade-offs                                                                                               | Plan                                                           |
| --------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| TOTP authenticator app (RFC 6238) | Broad support, no SMS provider, works across Web/Admin and mobile | Phishable; secret must be encrypted and protected from DB disclosure; clock-step/replay controls needed  | Preferred initial candidate, pending library/operations review |
| WebAuthn/passkeys/security keys   | Phishing-resistant, public-key credentials avoid shared TOTP seed | More implementation/platform/browser complexity; recovery and cross-device flows need design             | Evaluate if Admin risk/deployment requirements justify it      |
| SMS/email one-time codes          | Familiar channels                                                 | Delivery dependency, SIM swap/email takeover, latency/cost; email is not independent of account recovery | Not recommended as the sole Admin MFA factor                   |

Do not install/select a dependency until its maintenance, license, runtime and
platform compatibility, constant-time verification behavior, and RFC test
vectors are reviewed. For TOTP, generate a high-entropy secret, return
provisioning data only to an authenticated restricted enrollment flow, encrypt
the secret at rest with an external key/KMS and key version, and activate it
only after a valid confirmation code. Persist the last accepted time step or
equivalent to reject replay, and rate-limit guesses.

Generate one-time recovery codes after confirmation, display them once, store
only secure hashes, consume each atomically, and rotate/invalidate the set
when regenerated. Lost-factor reset must not rely solely on email password
recovery: require an independently verified support/owner-approved recovery
procedure, record dual-control/approval evidence if required, revoke every
session, disable the old factor, and force reenrollment. Require recent
password plus MFA for role changes, MFA disable/reset, recovery-code
regeneration, and other owner-designated sensitive actions.

Audit enrollment start/confirmation, failed challenges, recovery-code use,
factor disable/reset, and manual recovery. Never log passwords, tokens, OTPs,
TOTP seeds, recovery codes, or provisioning URIs. An `ADMIN` without a
confirmed factor may complete only a narrowly scoped MFA setup challenge; all
admin API and dashboard operations remain denied until setup is complete.

## 11. Flutter Integration Plan

Current Flutter has Riverpod, GoRouter, Dio, a home feature, and a single `/`
route; no auth UI, session provider, interceptor, or secure storage exists.

Proposed structure under `apps/mobile/lib/features/auth/`:

- `data/`: auth repository implementation, DTO serialization, token/session
  store abstraction, API calls.
- `domain/`: user/session entities, auth repository interface, use cases,
  typed auth state.
- `presentation/`: login/register/forgot-password forms only if recovery is
  approved; field validation and loading/error states.
- `core/`: Dio auth interceptor and route refresh integration, not business
  rules.

Use Riverpod for auth/session state. Add a secure storage package only after
platform compatibility, Android backup behavior, iOS Keychain behavior, and
dependency approval are verified. Store refresh token only in secure storage;
keep access token in memory. On app launch, attempt one refresh, then resolve
router state; avoid briefly displaying protected content before session
resolution. GoRouter redirect logic is navigation UX, not a server security
boundary. Cover token refresh concurrency, expired session, account switching,
and logout storage clearing.

## 12. Web Integration Plan

Current web is a Next.js scaffold with a locale switcher and shared health
client, but no auth flow or protected route. The client API URL comes from
`NEXT_PUBLIC_API_URL`; the health client does not yet attach authorization.

Plan:

- Study Next.js BFF first, as the provisional preferred direction. The repo
  has separate Next.js apps and shared health clients but no BFF routes,
  deployment manifests, production hostnames, reverse-proxy configuration, or
  domain topology. Therefore BFF suitability and the final design cannot yet
  be decided.
- Compare BFF server-side token/session handling and same-origin browser
  interface against direct API refresh cookies. Evaluate hosting runtime,
  serverless/edge constraints, API reachability, Web/Admin domain relationships,
  session persistence, operational cost, and CSRF boundary before approval.
- If BFF is selected, keep upstream refresh credentials server-side and expose
  only an opaque `HttpOnly; Secure` session cookie to the browser. Do not store
  refresh tokens in localStorage or sessionStorage. Protect cookie-authenticated
  mutations with CSRF defenses, Origin validation, and appropriate SameSite
  attributes.
- If deployment review rejects BFF, use direct API refresh cookies with
  `HttpOnly; Secure`, explicit `SameSite` policy, narrow path/domain, exact
  credentialed CORS allowlist, and CSRF tokens/Origin checks. CORS is not an
  authentication control.
- Add server/client route protection for UX, but require API guards for all
  protected data.
- Handle session expiry consistently, redirect to login without losing
  intended return path, and clear local state/cookie on logout.
- Do not persist tokens in localStorage or embed secrets in `NEXT_PUBLIC_*`
  variables.
- Keep Web and Admin browser sessions isolated if they use different
  sensitivity, hostname, or lifetime policies. Do not share a broad cookie
  domain by default; document whether separate cookie names/paths or distinct
  hosts are used after deployment topology is known.

## 13. Admin Integration Plan

Current Admin is a separate Next.js scaffold. `permission-types.ts` declares
resource/action types only; no role evaluation or authorization logic exists.

Plan:

- Add a distinct admin login experience and protected layout only after owner
  decides shared vs separate identity realm and provisioning policy. Public
  Admin registration is forbidden.
- Use the approved browser session pattern; do not treat frontend permission
  types as security controls.
- Require the API to resolve `ADMIN` and completed MFA assurance for every
  admin operation; `MODERATOR` is not an Admin substitute.
- Have server return only capabilities needed for presentation; API remains
  authoritative if UI state is forged.
- Admin users must enroll and confirm MFA before any administrative function
  is available. Before enrollment confirmation they may receive only a
  restricted setup challenge; no Admin session or protected Admin API access.
- Define admin session expiry, audit events, role changes, account suspension,
  and step-up policy before public exposure. Require recent password plus MFA
  for sensitive actions such as changing roles, disabling MFA, or changing
  recovery factors.
- Provide one-time recovery codes stored as hashes; recovery-code use consumes
  that code and triggers audit/notification. Lost-factor reset must use an
  independently verified support/owner-approved process, revoke all sessions,
  and force reenrollment. Email password recovery alone cannot reset MFA.
- No admin self-registration, role escalation, or default bootstrap password.
- Do not open Admin to production until mandatory MFA enrollment, challenge,
  recovery, reset, and bypass tests pass in the deployed topology.

## 14. Testing Strategy

### Backend

| Test type   | Coverage                                                                                                                                                                                                                                                                                                             |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Unit        | Password policy and hash/verify abstraction; identifier normalization; token claim validation; session state transitions; error mapping; role policy; safe logging/redaction behavior.                                                                                                                               |
| Integration | Prisma create/unique constraints; transactional user+credential creation; refresh rotation race; reuse revocation; logout/logout-all; reset-token one-time use; account state checks; Redis-backed rate limit behavior and Redis outage policy. Use disposable isolated PostgreSQL/Redis, never a developer/prod DB. |
| E2E         | Register/login/me; invalid credentials; unauthorized/protected route; expired access token; refresh success/rotation/reuse; current/all logout; role matrix; password change/reset; rate limits and generic recovery response. Assert HTTP status/body and cookies/headers.                                          |

Required backend cases explicitly include:

- Registration success and `PENDING_VERIFICATION` state; duplicate email after
  normalization; invalid data; generic response that does not enumerate
  accounts; registration never creates an authenticated session.
- Login by handle; login by verified email; reject unverified email and every
  pending account; invalid credentials produce indistinguishable safe errors.
- Verification token expiry, wrong purpose, replay, double-submit race, and
  provider failure without falsely claiming delivery.
- Expired access token; valid refresh; rotation; concurrent refresh; revoked
  refresh-token reuse; logout current/all; session revocation.
- Password reset token expiry/replay/wrong purpose; reset invalidates all
  sessions; duplicate reset requests remain non-enumerating.
- `USER`/`MODERATOR`/`ADMIN` capability matrix; `role`/`isAdmin` DTO injection
  cannot escalate privileges; all admin routes deny without `ADMIN`.
- No authenticated Admin session or administrative function is available
  unless MFA is confirmed. A password-only login may receive only a restricted
  enrollment/challenge response. Missing, pending, disabled, or failed MFA
  denies Admin access. Verify Admin routes reject password-only and pre-auth
  challenge tokens.
- MFA seed is encrypted at rest; TOTP replay and brute-force guesses reject;
  recovery codes are shown once, hashed at rest, consumed once, and replay
  rejects; factor reset is denied without independent recovery proof; each
  lifecycle event is audited without secret material.
- Legacy claim succeeds only with valid trusted proof; wrong/missing proof
  cannot bind email or set password; missing evidence routes to manual support;
  concurrent claim attempts cannot both succeed and IDs/handles remain stable.
- Rate limiting and safe behavior when Redis is unavailable; email provider
  timeout/failure and retry/outbox behavior; no security control silently
  fails open.
- CSRF and Origin checks, `HttpOnly`/`Secure`/`SameSite` cookie attributes,
  BFF session behavior or approved direct-API fallback, CORS allowlist,
  missing/incorrect JWT issuer/audience/algorithm, and sensitive-log redaction.

### Flutter

- Unit: validators, repository error mapping, auth state transitions, refresh
  policy.
- Integration: secure token-store abstraction with fake/platform test,
  Dio refresh single-flight, retry once, token clear on logout.
- Widget/router: registration/login validation, loading/error states,
  protected navigation while session resolves, unauthenticated redirect,
  logout, expired session.

### Web and Admin

- Unit/component: form validation, session provider/bootstrap, API
  unauthorized handling, permission display.
- Integration: cookie/credential and CSRF behavior against API test server,
  BFF session boundaries or direct-cookie fallback, cookie flags, expired
  refresh, logout clear, account/role state rendering, Admin MFA enrollment
  and step-up.
- E2E: login, protected page, session expiry, unauthenticated API request,
  role restriction, logout, CSRF attempt, and direct API attempts to prove
  route hiding is not the only control. Assert Admin access is blocked until
  MFA setup is complete and remains blocked for password-only login.

### Contract and migration

- OpenAPI generation/diff and request/response schema tests.
- Migration tests from a copy of the current baseline including credentialless
  users with null email, handle/email normalization collisions, claim status,
  unique constraints, rollback/restore procedure, and concurrent claim. Never
  use live production data in CI.

## 15. Milestones

Milestones are ordered and gated. No milestone begins until the owner approves
its blocking decisions. File lists are expected change areas, not permission
to modify them now.

### 2.1 — Identity decisions, data design, and migration rehearsal

- **Goal:** Translate approved identity decisions into final normalization,
  email-provider, role, MFA, legacy-claim, session, and additive migration
  designs.
- **Expected files:** `apps/api/prisma/schema.prisma`, migration/seed files,
  claim/MFA/audit models, auth ADR/docs, test fixtures, data-preflight
  tooling.
- **Dependencies:** Approved decisions in section 21; select and cost an email
  provider before any production verification/recovery commitment; inspect
  actual target DB and backup process.
- **Tasks:** Finalize canonical handle/email normalization; email nullable for
  legacy records; status transitions; credentials/sessions/separate
  verification and reset tokens; MFA encrypted-factor/recovery-code data;
  role assignment/audit model; claim state/evidence rules; `AuthAuditEvent`;
  preflight query and collision report; test migration rehearsal.
- **Acceptance:** Existing User IDs/handles/data preserved; email is never
  fabricated; no silent collision resolution; no default password; unproven
  legacy users are claim-required/manual-review; role/MFA/email recovery
  constraints approved; downgrade/restore limitations documented.
- **Tests:** Prisma validation/generation; migration from clean and baseline
  fixture DB; nullable legacy email, normalized uniqueness, token purpose,
  MFA/recovery, claim concurrency, relation and audit checks.
- **Risks:** Unknown real-data volume, collisions, unavailable evidence,
  provider cost/deliverability, MFA recovery abuse.
- **DoD:** Reviewed schema/ADR, email operations gate, owner-approved role/MFA
  and claim policies, and tested migration plan; no production data touched
  without explicit authorization.

### 2.2 — Backend identity and password core

- **Goal:** Implement pending registration, verified-email activation,
  handle-or-verified-email login, safe legacy claim, password hashing, and
  `/me`.
- **Expected files:** `apps/api/src/auth/**`, `users/**`, common DTO/guards/
  errors, provider/outbox adapter, Prisma schema/migration, API tests,
  `docs/openapi.yaml`.
- **Dependencies:** 2.1; operational email provider must be selected and
  configured for delivery before real verification can be called complete.
- **Tasks:** Add Argon2id hashing/rehash policy and approved password screen;
  normalization; transactional pending registration and `USER` assignment;
  separate verification token/outbox; verified email activation; handle/email
  login; generic non-enumerating errors; legacy claim proof and manual-support
  fallback; redaction.
- **Acceptance:** No session before email verification; no email login before
  `emailVerifiedAt`; provider failure leaves account pending without claiming
  delivery; claim cannot bind unproven email; no role input accepted.
- **Tests:** Registration duplicate-normalized-email, email verification
  expiry/replay, provider failure, handle/email login, unverified rejection,
  account enumeration, valid/invalid/missing/concurrent legacy claim.
- **Risks:** Hash cost/DoS, email deliverability, enumeration, false claim
  evidence, migration compatibility.
- **DoD:** Backend core behaves per approved API contract and security tests
  pass; email verification is not called production-ready without provider
  integration and operational evidence.

### 2.3 — Access tokens, sessions, and refresh rotation

- **Goal:** Complete session lifecycle and current/all-device logout.
- **Expected files:** auth token/session services, Prisma session models,
  guards, config validation, API client contract/tests.
- **Dependencies:** 2.2; approved token algorithm/key management, lifetimes,
  browser/mobile token transport and revocation semantics.
- **Tasks:** Sign/verify access tokens; persist hashed refresh chain; rotate
  transactionally; detect reuse; list/revoke sessions; logout; secret
  rotation strategy.
- **Acceptance:** Expiry, rotation, race and reuse semantics work; revoked
  sessions reject protected calls per approved semantics; raw refresh values
  are never persisted or logged.
- **Tests:** Unit claim/key checks; integration rotation/reuse/concurrency;
  E2E current/all logout and expired access/refresh.
- **Risks:** Concurrent refresh, key leakage, stateless access lingering,
  clock skew.
- **DoD:** Session lifecycle and key operations are documented and test-passed.

### 2.4 — Authorization, abuse controls, and security hardening

- **Goal:** Enforce the approved role matrix, mandatory Admin MFA, abuse
  controls, and security hardening.
- **Expected files:** API guards/decorators, role seed/bootstrap, Redis
  limiter, config, logging filter, security tests.
- **Dependencies:** 2.1–2.3; approved role capability boundaries, MFA
  mechanism/dependency, secret encryption/key operations, Redis outage policy,
  Admin bootstrap and MFA recovery policy.
- **Tasks:** Deny-by-default auth/role guards; protected route inventory;
  distributed throttling; TOTP/WebAuthn selected-factor enrollment/challenge;
  encrypted MFA secret; recovery-code hashing/one-time use; independently
  verified MFA reset; step-up for sensitive actions; secure error/log
  redaction; CSRF/CORS controls as applicable; controlled role assignment and
  audit.
- **Acceptance:** Every protected route has a test; every admin route denies
  access unless caller has `ADMIN` and confirmed MFA; `MODERATOR` is not Admin;
  no privilege escalation through DTO; throttling cannot silently disable;
  recovery cannot become an MFA bypass.
- **Tests:** USER/MODERATOR/ADMIN matrix, DTO role injection, MFA setup
  incomplete/invalid/replay/guess/recovery/reset/bypass cases, rate-limit and
  Redis-down integration, CSRF, log redaction, role/MFA audit.
- **Risks:** Accidentally public route, MFA lockout/recovery compromise,
  dependency compromise, outage if Redis policy is fail-closed.
- **DoD:** Security review findings are resolved or explicitly accepted before
  clients rely on authorization.

### 2.5 — Flutter authentication

- **Goal:** Integrate mobile account flows and resilient session handling.
- **Expected files:** `apps/mobile/pubspec.yaml`, `lib/features/auth/**`,
  `lib/core/data/**`, `lib/core/router/**`, tests, generated API client after
  contract approval.
- **Dependencies:** 2.2–2.4 contract stability; secure-storage dependency
  approval.
- **Tasks:** Auth data/domain/presentation layers; login/register; session
  bootstrap; secure refresh storage; Dio refresh interceptor; protected GoRouter
  redirects; logout.
- **Acceptance:** Tokens stored per policy, refresh safely serialized, logout
  clears state/storage, route redirects do not expose protected UI while
  loading.
- **Tests:** Validator/state unit; secure-store and Dio integration; form and
  route widget/E2E tests on supported platforms.
- **Risks:** Platform keychain/keystore behavior, emulator vs production API
  URLs, parallel refresh.
- **DoD:** Android and iOS build/test on supported CI or documented device
  matrix; generated client is integrated only if it is approved and verified.

### 2.6 — Web and Admin authentication

- **Goal:** Add browser login/session handling and Admin enforcement only after
  deployment review; integrate mandatory Admin MFA.
- **Expected files:** `apps/web/src/**`, `apps/admin/src/**`, API CORS/cookie
  configuration, tests, environment examples/docs.
- **Dependencies:** 2.3–2.4; inspect and approve deployment hostnames/hosting
  before choosing BFF or direct API cookies; Admin MFA and recovery policies
  approved.
- **Tasks:** Compare Next.js BFF against Direct API; implement selected
  architecture; cookie/session bootstrap; CSRF and exact CORS; logout;
  protected layouts; Admin role gates; TOTP/WebAuthn UX, recovery-code
  display/reset flow and step-up.
- **Acceptance:** No refresh token in JS-readable storage; BFF/direct choice
  justified by actual deployment; cookies use approved flags; API rejects
  unauthorized/underprivileged/no-MFA Admin calls regardless of UI.
- **Tests:** Unit/component, API integration, browser E2E for BFF/direct
  behavior, cookie flags, CSRF, expired session, unauthorized requests, role
  restrictions, MFA setup gate/challenge/recovery and logout.
- **Risks:** Cross-site deployment, cookie scoping, XSS, credentialed CORS,
  Admin MFA bypass/lockout.
- **DoD:** Web and Admin independently pass auth E2E on the agreed topology;
  Admin remains closed to production until mandatory MFA and recovery tests
  pass.

### 2.7 — Recovery, verification, and integrated security testing

- **Goal:** Complete email-based password recovery and integrated security
  tests; prove claim, email, MFA, and provider-failure handling.
- **Expected files:** API email/outbox and token adapters, Prisma reset/
  verification/claim/MFA/audit models, Flutter/Web/Admin recovery surfaces,
  OpenAPI and integration/E2E tests.
- **Dependencies:** 2.1–2.6 plus a selected, configured, cost-reviewed email
  provider and confirmed operational ownership; approved manual support
  procedure for claims and MFA reset.
- **Tasks:** Issue separate email verification and reset tokens; neutral reset
  response; one-time expiry/replay handling; reset invalidates all sessions;
  provider retry/failure status; claim fallback and race testing; MFA
  recovery-code misuse/reset testing; cross-client E2E.
- **Acceptance:** Tokens cannot cross purposes or replay; unknown account
  response does not enumerate; provider failure is never represented as
  successful delivery; no account activates without verification; no legacy
  claim finishes without proof; no Admin recovery bypasses MFA policy.
- **Tests:** Real-provider sandbox/integration and fake provider tests; timeout,
  outage, retry, expiry/replay, enumeration, rate limits, claim evidence and
  race, MFA recovery/bypass E2E.
- **Risks:** Provider cost/deliverability, support staffing, privacy
  obligations, weak historical claim evidence.
- **DoD:** Email Recovery is not ready until provider configuration,
  deliverability, failure handling, and cost are approved and tested. If these
  gates are unmet, Phase 2 cannot claim recovery readiness or production
  completion.

### 2.8 — Documentation, deployment readiness, and final audit

- **Goal:** Reconcile docs/OpenAPI/config/security and independently verify
  Phase 2.
- **Expected files:** `docs/API.md`, `SECURITY.md`, `DATABASE.md`,
  `DEVELOPMENT.md`, `ROADMAP.md`, OpenAPI artifact, deployment runbook,
  verification report.
- **Dependencies:** 2.1–2.7; do not waive mandatory verified email, Admin MFA,
  or legacy claim requirements. A failed provider gate blocks production
  release of verification/recovery-dependent flows.
- **Tasks:** Contract drift check; environment/secret inventory; migration and
  backup checklist; test matrix; admin bootstrap and incident/revocation
  procedures; final security review.
- **Acceptance:** Docs match code; no false feature claims; migration status,
  tests, build, endpoint behavior, email-provider readiness, Admin MFA gate,
  and claim/support process are recorded with actual outcomes.
- **Tests:** Full approved unit/integration/E2E/build/lint/Prisma/contract
  suite; security checklist and manual review.
- **Risks:** Last-minute domain/secrets differences and untested deployment
  configuration.
- **DoD:** Owner accepts evidence, open risks, and production launch gates.

### Dependency order

`2.1 → 2.2 → 2.3 → 2.4`; then `2.5` and `2.6` can proceed in parallel once the
contract/session behavior is stable. `2.6` also depends on the approved
deployment-domain review and backend MFA enforcement. `2.7` depends on the
approved/configured email provider, claim evidence process, and relevant
clients. `2.8` is final. This preserves the milestone order; Admin production
exposure remains blocked until MFA setup, challenge, recovery, and bypass tests
pass.

## 16. Risks & Dependencies

- **Email provider not selected/configured:** no SMTP or email delivery
  service is assumed; verification and recovery cannot be production-ready
  until provider, cost, credentials, delivery, retries, and operational owner
  are confirmed.
- **Deployment topology absent:** repository only shows local Compose and
  Next configs; no hostnames, deployment manifests, proxy, or BFF routes were
  found. BFF is preferred for study only, not a final decision.
- **Legacy claim evidence unknown:** old records may have no email or
  credential. Without reliable proof, automatic claim must stop for manual
  support review; no new email can be attached based only on user assertion.
- **Normalization collisions:** existing handle uniqueness does not define
  case-folding/Unicode policy; `email` does not yet exist. Preflight is
  mandatory before unique indexes.
- **Admin MFA operations:** factor choice, encryption key custody, recovery,
  admin bootstrap and operator approval process require operational ownership.
- **Roles not product-defined:** USER/MODERATOR/ADMIN are approved, but actual
  moderator/admin actions are not; unspecified capabilities must remain denied.
- **Password abuse controls:** Argon2id and local compromised-password
  screening require cost benchmarking, data-source/license review, and
  anti-DoS throttling.
- **Security dependencies absent:** hashing/JWT/MFA/rate-limit/secure-storage
  packages and licenses/platform support require review.
- **Redis is optional at API startup:** auth throttling must fail according to
  an explicit policy rather than silently bypassing limits.
- **Logging filter currently logs exception response/stack:** auth-specific
  redaction must be tested before credentials, tokens, MFA, or PII pass
  through it.
- **OpenAPI drift:** runtime Swagger and generator YAML are separate artifacts;
  auth contracts need reproducible export/diff.
- **Operational gates:** key rotation, backups, support-runbook, email
  monitoring, MFA reset, session revocation, and incident response are not
  present in Phase 1.

## 17. Architecture Decisions

| Decision                 | Options and trade-offs                                                                                                                                                                                                                         | Recommendation/status                                                                                                                                                                                              | Impact                                                                                                                          |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| Login identity           | Handle only is simple but recovery is weak; email login requires verified ownership and provider operations.                                                                                                                                   | **Owner-approved:** BOTH handle and verified email. New registration requires handle/email/password.                                                                                                               | API normalization/unique indexes; all clients support a single identifier field; email not usable until verified.               |
| Activation/recovery      | Immediate activation reduces friction but risks unverified contact; email verification depends on delivery reliability.                                                                                                                        | **Owner-approved:** begin pending; activate and issue session only after successful verification. Email recovery approved but provider is not selected.                                                            | API state flow and all clients; release gate for email provider.                                                                |
| Legacy accounts          | Immediate claim from public identifier is unsafe; support proof is slower but safer if no channel exists.                                                                                                                                      | **Owner-approved:** CLAIM with trusted evidence; if none, manual support review.                                                                                                                                   | Preserve IDs/handles/data; no email binding or password/session before proof and verified email.                                |
| Roles                    | Enum is simple; role table supports controlled assignments; granular permissions add complexity.                                                                                                                                               | **Owner-approved:** USER/MODERATOR/ADMIN only; no SUPER_ADMIN. Keep capability list minimal, deny unspecified actions.                                                                                             | API authorization guards; Admin UX reflects but cannot enforce access. Role-assignment operator remains operationally pending.  |
| Admin MFA                | TOTP is broadly compatible but phishable; WebAuthn is phishing-resistant but more complex; email/SMS codes add delivery weaknesses.                                                                                                            | **Owner-approved:** mandatory MFA for ADMIN, not MODERATOR. TOTP is the initial candidate to evaluate; factor mechanism/dependency not final.                                                                      | API blocks Admin without completed MFA; Web/Admin enrollment/challenge/recovery flows; no production Admin launch before tests. |
| Browser architecture     | Next.js BFF can keep upstream tokens out of browser JS and provide same-origin calls but adds routes/session operations and hosting constraints. Direct API cookies simplify calls but require cross-origin cookie, CSRF and CORS correctness. | **Owner-approved direction:** study BFF first. **Not final:** inspect deployment domains/hosting before selecting. If unsuitable, Direct API with HttpOnly/Secure cookies, CSRF, exact CORS and reviewed SameSite. | Web/Admin architecture and API cookie/CORS; no localStorage/sessionStorage refresh tokens in either option.                     |
| Password policy          | Composition rules burden users; no maximum enables resource abuse.                                                                                                                                                                             | **Owner-approved minimum 15.** Proposed max 256 Unicode code points and 1024 UTF-8 bytes; support long passphrases, no arbitrary composition rules; screen compromised passwords locally/privacy-preservingly.     | API DTO/hash work and all registration/reset forms. Screening dataset and update process need approval.                         |
| Password hashing         | Argon2id, scrypt, bcrypt.                                                                                                                                                                                                                      | Recommend benchmarked Argon2id; exact implementation/dependency pending compatibility, license and resource review.                                                                                                | API only; no password hashing in clients.                                                                                       |
| Access-token signing     | HS256 shared key, RS256 asymmetric, managed identity provider.                                                                                                                                                                                 | Provisional RS256 with externally managed key and rotation; owner/security review required.                                                                                                                        | API signs; clients treat token opaque; key management and `kid` rotation operationally required.                                |
| Refresh/session          | JWT refresh or opaque token; PostgreSQL vs Redis authority.                                                                                                                                                                                    | Opaque rotating refresh token, digest-only PostgreSQL storage, PostgreSQL authoritative for session/revocation.                                                                                                    | Mobile secure storage; browser cookie/BFF; API transaction/concurrency design.                                                  |
| Admin identity/bootstrap | Shared identity vs separate provider; in-band role route vs controlled provisioning.                                                                                                                                                           | No public Admin registration; controlled, audited operator provisioning; MFA mandatory. No SUPER_ADMIN.                                                                                                            | Owner must define who can assign/revoke ADMIN/MODERATOR and how first Admin is provisioned.                                     |
| Email provider           | SMTP or managed email API; synchronous send vs durable outbox.                                                                                                                                                                                 | No provider assumed. Prefer durable outbox + provider adapter; choose provider, costs, credentials, delivery/monitoring/retry owner before implementation/release.                                                 | Registration verification and password recovery cannot be production-ready until approved and tested.                           |
| OpenAPI                  | Manual YAML, code-first runtime Swagger, OpenAPI-first.                                                                                                                                                                                        | Prefer Nest metadata as source with reproducible export and CI drift detection; not implemented.                                                                                                                   | API/Dart generation; TypeScript packages remain separate and Flutter never imports TS.                                          |
| Redis outage/rate limit  | Fail open, fail closed, alternate limiter.                                                                                                                                                                                                     | Never silently bypass; choose controlled `503` or approved alternate limiter and alerting. Exact availability policy remains pending.                                                                              | API auth availability; clients need safe retry messaging.                                                                       |

## 18. Decision Log

| Decision         | Owner direction                | Status in this plan                                                                                          |
| ---------------- | ------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| Identifier       | BOTH: handle or verified email | Accepted requirement                                                                                         |
| Email recovery   | EMAIL                          | In scope, gated on provider selection/configuration/testing; no provider or SMTP assumed                     |
| Activation       | VERIFIED                       | Pending until verification; no authenticated session before successful email verification                    |
| Roles            | USER + MODERATOR + ADMIN       | Accepted; no SUPER_ADMIN; public signup USER only; role assignment operator details pending                  |
| Browser          | RECOMMEND BFF                  | BFF is first option to evaluate; final decision deferred until actual domains/hosting are inspected          |
| MFA              | REQUIRED_ADMIN                 | Mandatory for Admin functions; not extended to Moderator; TOTP candidate only, implementation choice pending |
| Legacy users     | CLAIM                          | Trusted proof required; otherwise manual support review; preserve existing identity data                     |
| Password minimum | 15                             | Accepted; passphrases/no composition rules; proposed max and screening implementation pending review         |
| Provider/cost    | Not specified                  | Operational decision pending; no external service assumed or represented as connected                        |

## 19. Acceptance Criteria

Phase 2 is acceptable only when all approved items below are satisfied:

1. Approved identity decisions are implemented: registration requires handle,
   email, and password; login accepts handle or verified email only; every new
   account remains pending until email verification; no full session before
   activation.
2. Prisma migration is additive and preflighted; it preserves existing IDs,
   handles, and data; old accounts may have null email and use secure claim;
   collisions/evidence failures are not bypassed; backup/restore is rehearsed.
3. Email verification and reset use separate hashed, expiring, single-use
   purpose tokens; provider choice/configuration/cost and failure/retry behavior
   are approved; delivery failure never claims success.
4. Passwords have a 15-character minimum, support long passphrases, reject
   over-limit input without truncation, avoid arbitrary composition rules, and
   are hashed using the approved memory-hard algorithm; raw
   credentials never appear in database, logs, analytics, or client storage.
5. Registration/login/current-user/session/claim/MFA endpoints match reviewed
   OpenAPI schemas and enforce strict validation.
6. Access signature/claims/expiry are validated; refresh tokens rotate,
   replay is detected, logout revokes sessions, and multi-device semantics
   match the approved policy.
7. `USER`, `MODERATOR`, and `ADMIN` permissions match the documented matrix;
   role assignment is controlled/audited; DTO role injection cannot escalate.
8. Every Admin function is denied unless account has `ADMIN` and completed
   mandatory MFA; recovery and sensitive-action step-up meet approved policy.
9. Legacy claim requires trusted proof before verified email binding/password
   setup; unknown proof routes to manual support; concurrent claims cannot
   both succeed.
10. Browser architecture is chosen only after deployment review; BFF is
    evaluated first, or a documented Direct API fallback implements
    HttpOnly/Secure/SameSite cookies, CSRF defenses, and exact CORS. No refresh
    tokens are persisted in localStorage/sessionStorage.
11. Authenticated and role checks are applied by the backend to every
    protected route. Direct HTTP access proves UI hiding is not relied upon.
12. Redis rate-limit outages follow an explicit tested policy; auth endpoints
    are not silently unthrottled.
13. Flutter uses secure refresh-token persistence and safe refresh/retry/logout
    behavior. Web/Admin avoid JS-persisted refresh credentials and implement
    agreed CSRF/CORS controls.
14. Tests cover required verification, reset, role, MFA, claim, provider-failure,
    CSRF/cookie/BFF, Redis-failure, enumeration, replay, and concurrency cases
    across backend and clients.
15. Tests cover required unit/integration/E2E cases across backend and
    clients, including concurrency, abuse, roles, expiry, and logout.
16. OpenAPI/client contract drift is checked reproducibly; generated Dart
    client is integrated only if generation and compatibility are verified.
17. Secrets/configuration, Admin MFA bootstrap/recovery, logging redaction,
    incident revocation, and deployment prerequisites are documented and
    reviewed.

## 20. Definition of Done

- Approved architecture decisions and explicit out-of-scope list are recorded.
- Schema/migrations and data migration handling are reviewed; no user data is
  lost or silently reassigned.
- API, Flutter, Web, and Admin implementations meet their scoped acceptance
  criteria and use backend authorization as the security boundary.
- Full relevant test/build/lint/analyze/contract/migration suite passes with
  actual exit results recorded; failures are fixed or explicitly accepted as
  blockers, not hidden.
- Security review checks password handling, token lifecycle, cookies/CSRF,
  rate limits, admin role assignment, mandatory MFA enforcement/recovery,
  legacy claim proof, redacted logs, and secret handling.
- Deployment runbook covers key provisioning/rotation, database backup,
  session revocation, Redis behavior, email provider configuration/failure
  handling, MFA recovery, legacy support review, and incident handling.
- API/OpenAPI/docs match implementation; no planned feature is described as
  implemented until verified.
- Admin is not opened to production until all Admin accounts are enrolled in
  MFA and setup, challenge, recovery, reset, and bypass tests pass.
- Email verification/recovery is not declared production-ready until an email
  provider is approved, configured, costed, monitored, and tested.
- Browser BFF/direct-cookie selection is recorded only after actual deployment
  domains and hosting topology have been reviewed.
- Owner explicitly accepts residual risks and authorizes closure of Phase 2.

## 21. Questions Requiring Owner Approval

The decisions in the Decision Log are treated as approved direction. The
following operational details remain blocking; recommendations elsewhere are
not additional owner approvals.

1. **Email provider and operations:** Which provider may send verification and
   recovery messages? Who owns SMTP/API credentials, domain authentication
   (SPF/DKIM/DMARC), cost/budget, deliverability monitoring, retries, provider
   outage response, and retention? No provider/account is assumed.
2. **Handle/email normalization:** Approve character sets, Unicode policy,
   handle/email length, case-folding semantics (especially email local-part),
   IDNA handling, and collision review process. Confirm no automatic
   renaming/merging of legacy handles.
3. **Deployment topology/BFF:** Provide production hosting/runtime and
   Web/Admin/API hostnames, reverse-proxy/network path, and same-site/cross-site
   relationships. Only then choose Next.js BFF or Direct API cookie fallback
   and finalize `SameSite`, `Secure`, `HttpOnly`, cookie scope, CSRF, and CORS.
4. **Role capability and assignment:** Which concrete operations may
   MODERATOR and ADMIN perform once product domains exist? Who may grant/revoke
   each role and provision the first Admin? Role-changing authority remains
   restricted until a controlled operator procedure is approved.
5. **Admin MFA mechanism and operations:** Approve TOTP vs WebAuthn/security
   key after dependency/platform review; identify encryption-key/KMS owner,
   enrollment policy, recovery-code count/rotation, independent recovery
   proof, support/operator approval, user notification, and audit retention.
6. **Session/token policy:** Confirm access and refresh idle/absolute
   lifetimes, simultaneous device limits, immediate vs expiry-bounded access
   revocation, refresh-token reuse response scope, and how lost devices are
   reported. The values in section 8 are provisional only.
7. **Legacy proof/support:** What trusted historical evidence or channel is
   actually available for old accounts? Define manual review staffing,
   evidence minimization/retention, independent approval, dispute/appeal, and
   support-agent audit. If no trustworthy evidence exists, automated claim
   remains blocked.
8. **Password screening:** Approve the local compromised/common-password
   dataset source, license, update cadence, offline behavior, and whether any
   privacy-preserving external lookup may be used. The 15-character minimum
   and no-composition-rule policy are approved; max is proposed at 256 code
   points/1024 UTF-8 bytes.
9. **Cryptographic/secret operations:** Approve Argon2id library/parameters,
   JWT library and provisional RS256/key-management approach, key rotation
   ownership, MFA encryption key mechanism, and secret manager/KMS available
   in target deployment.
10. **Redis outage policy:** Choose controlled `503` for protected auth
    throttling or specify a tested alternate distributed limiter and required
    availability/alerting target; fail-open is not the default.
11. **Audit/privacy retention:** Approve retention and access controls for
    authentication, role, MFA, claim, and email delivery audit events; define
    session/device metadata retention and account disable/deletion policy.
12. **Dependency approval:** Authorize adding vetted password-hash/JWT/MFA/
    rate-limit/email/secure-storage dependencies after compatibility, license,
    security maintenance, and platform review.

Email-based recovery is an approved product requirement but is not
implementation/release-ready until question 1 is resolved and provider
integration is tested. Admin MFA is a release gate regardless of unresolved
factor vendor choice. BFF remains the preferred option to investigate, not a
final architecture decision until question 3 is answered.
