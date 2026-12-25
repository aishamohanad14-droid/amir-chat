# AMIR CHAT — Phase 2.3

# Consolidated Authentication Schema and Synthetic Test Specification

**Status:** Documentation only. No implementation is authorized.

## Policy status labels

- **APPROVED POLICY:** Owner decision is final and must not be reopened.
- **APPROVED FOR STUDY:** Direction is approved, but selection requires a
  separate technical gate.
- **TECHNICAL DETAIL PENDING:** Approved policy exists; implementation details
  remain to be specified and reviewed.
- **OWNER DECISION PENDING:** A final choice not decided by the approved Gates.
- **IMPLEMENTATION BLOCKED:** A required prerequisite prevents implementation.

## 1. Repository baseline

The current Prisma schema contains only `User(id, handle, displayName,
createdAt, updatedAt)`, and exact `handle` uniqueness. The only migration
creates this table and exact handle index. It contains no seed rows or foreign
keys.

NestJS registers empty Auth and Users modules. The API has ConfigModule,
global ValidationPipe, Swagger bearer metadata, CORS, a PostgreSQL
PrismaService, Redis integration, and health logic. It has no JWT guard,
password handling, MFA, roles, auth DTO, session repository, or protected auth
endpoints.

Redis currently warns and remains available while Redis is unavailable. This
must not become a fail-open security behavior. Web and Admin have health-only
clients. Flutter has Dio/GoRouter scaffolding and no auth interceptor or
secure-storage implementation. Existing tests cover only API root/health.

## 2. Gate A — Identity and handles

### APPROVED POLICY

- Handles contain 3–30 Unicode code points.
- Apply NFC to the display input.
- Full Unicode case folding and canonicalization use
  `NFC(full_casefold(NFC(handle)))`.
- Preserve display spelling.
- Allowed characters are Unicode Letters, Unicode Decimal Digits, underscore,
  and hyphen.
- Underscore and hyphen are internal only.
- Repeated or adjacent separators are prohibited.
- Combining marks are allowed only after a base letter.
- Leading marks and marks after digits or separators are prohibited.
- Reject whitespace, controls, invisible characters, bidi controls, and
  default-ignorable characters.
- Display handle maximum: 120 UTF-8 bytes.
- Canonical handle maximum: 256 UTF-8 bytes.
- Reserved names use a versioned registry.
- UTS #39 is used for confusable detection.
- PostgreSQL `LOWER()` is not a substitute for Unicode case folding.
- Unicode and UTS #39 versions must be pinned and upgrades reviewed.
- Canonicalization must be identical for registration, login, handle change,
  and migration preflight.
- Existing accounts must not be merged or renamed automatically.

### TECHNICAL DETAIL PENDING

- The final stored display representation remains an owner decision. This
  means that, after validation, NFC may be used to normalize the display text
  for comparison or canonicalization, but validation-time NFC alone does not
  authorize replacing the submitted/displayed spelling in storage. Possible
  forms are: preserve the original spelling where feasible, or store an
  NFC-normalized representation. Until the owner decides, implementations
  must not silently change existing handles or stored display handles.
- Preserve display spelling if it is stored: spelling/casing/visual form must
  not be treated as canonical identity. Canonical uniqueness is always the
  separately stored/full-casefolded value.
- Exact Unicode library/runtime versions and upgrade procedure.
- Reserved-name list ownership and update policy.
- Display/canonical validation implementation and aggregate collision report.

## 3. Gate B — Password and MFA

### APPROVED POLICY

- Minimum password length: 15 characters.
- Maximum password length: 1024 UTF-8 bytes.
- Passwords use Argon2id.
- Locally maintained compromised-password list screening is required.
- TOTP uses SHA-1, six digits, a 30-second period, and ±1 time-step.
- TOTP secrets use AES-256-GCM.
- TOTP encryption keys are externally managed in a KMS/Secret Manager.
- Encryption keys are versioned and require gradual re-encryption.
- Recovery codes are ten one-time codes.
- Recovery-code digests use HMAC-SHA-256 with an independent key.
- Recovery-code regeneration requires password plus TOTP.
- Regeneration atomically invalidates the previous recovery batch.
- MFA reset requires independent proof plus two Security approvals.
- Recent MFA assurance is 10 minutes for sensitive operations.
- MFA is mandatory for ADMIN and is not mandatory for MODERATOR.

### TECHNICAL DETAIL PENDING

- Exact Argon2id cost parameters require benchmarked values.
- Exact KMS provider and key-management product.
- AEAD nonce construction, key-version record format, and re-encryption runbook.
- Recovery-code entropy/format and independent HMAC key rotation.
- Password max handling must measure UTF-8 bytes and reject over-limit input
  without truncation.

## 4. Gate C — Sessions and refresh

### APPROVED POLICY

- Access token lifetime: 10 minutes.
- Refresh token lifetime: 30 days.
- Absolute AuthSession lifetime: 30 days from creation.
- Idle timeout: 7 days.
- Refresh token rotates on every use.
- Refresh tokens are opaque and stored only as digests.
- PostgreSQL is authoritative for sessions and revocation.
- Redis is not authoritative for authentication or session revocation.
- Redis-dependent security controls fail closed.
- RS256 is provisional and remains subject to key-management review.
- Refresh retry window: 30 seconds.
- Concurrent refresh uses PostgreSQL CAS/row lock and has one winner.
- Missing or invalid Idempotency Key on stale refresh rejects the request and
  revokes the affected token family.
- Stale refresh reuse revokes the affected session/token family by default,
  not unrelated device sessions.
- Session listing and revocation are supported.
- Logout revokes the current session only.
- Logout All is separate and revokes all account sessions.
- No fixed concurrent-session limit is approved.

### APPROVED FOR STUDY

- HMAC successor derivation may be studied only after independent
  cryptographic review.
- Cryptographic review must verify domain separation, key lifecycle, bounded
  replay behavior, and token/digest separation.
- If the study is rejected or unavailable, implementation must fail closed
  rather than add an unbounded grace period.

### TECHNICAL DETAIL PENDING

- Refresh idempotency record schema and operation-key retention.
- Exact clock source and tolerance for 10-minute/7-day/30-day boundaries.
- Logout All retention of an explicitly selected calling session is not
  authorized; default is revocation of all account sessions.

## 5. Gate D — Claim, bootstrap, outbox, audit and browser

### APPROVED POLICY

- Legacy claim must use trusted non-public historical evidence.
- Automated claim requires a non-public proof channel.
- Legacy claim transitions to manual review when proof is insufficient.
- An independent reviewer authorizes legacy claim decisions.
- Legacy ADMIN claims require two independent reviewers plus Security Owner
  approval.
- Appeal decisions require an independent appeal reviewer.
- Identity/account changes remain held while claim review is pending.
- Initial Admin bootstrap requires two independent people:
  Operator and Approver.
- Bootstrap targets a fixed existing User ID only after registration and
  verified email.
- Bootstrap authorization is short-lived, one-time, and stored only as a digest
  bound to the target account.
- No Admin privilege or Admin session is usable before TOTP confirmation.
- Incomplete bootstrap is invalidated; recovery requires fresh approval.
- Audit retention is 12 months initially.
- Audit controls must be tamper-resistant.
- Audit access is restricted and access to audit records is itself logged.
- No secrets are stored or emitted in logs.
- Next.js BFF is evaluated first; a final browser topology decision remains
  pending deployment domains and hosting.
- Email provider selection remains pending.
- Email verification/reset delivery uses a transactional outbox.

### TECHNICAL DETAIL PENDING

- Approved evidence types and support evidence handling.
- Operator/Approver identities and authorization channel.
- Bootstrap authorization TTL and recovery account procedure.
- Email provider, domain authentication, cost, credentials, and monitoring.
- BFF/direct API topology and cookie/CSRF/CORS behavior.

## 6. Proposed sensitive data model

The following is design-only. It does not change Prisma or create tables.

### User

Preserve existing `id`, `handle`, `displayName`, `createdAt`, and `updatedAt`.
Proposed identity fields: `handleNormalized`, `email`, `emailNormalized`,
`emailVerifiedAt`, `status`, and `lastPasswordChangedAt`.

Existing legacy data must not receive fabricated email or verification
timestamps.

### UserCredential

- `passwordHash`: encoded Argon2id hash, plaintext never stored.
- Access restricted to authentication services.
- Retention follows account policy.
- Loss requires password reset/recovery and session revocation.

### AuthSession

- stores session metadata and expiry, digest not password secret.
- `mfaVerifiedAt`, `mfaMethod`, and `mfaAssuranceVersion` distinguish
  password-only/pre-MFA and MFA-complete sessions.
- Database rows are authoritative.
- Revocation is immediate at protected request/session checks.

### RefreshToken and family

- `tokenHash`: opaque refresh-token digest only.
- `familyId`, `sessionId`, issued/consumed/revoked/expiry timestamps.
- successor relation and reuse marker.
- The HMAC successor is not stored raw and is unimplemented/under study.
- Retention covers enough history for reuse detection, then securely ages out.

### RefreshIdempotencyRecord

Design-only concept. It is separate from `RefreshToken` and represents one
bounded refresh rotation attempt:

- logical relations to `AuthSession`, refresh-token family, previous token
  record, successor token record when accepted, and operation ID
- an HMAC/digest of the per-request Idempotency Key, never the raw key
- creation time and exact 30-second expiry
- accepted/result state and the successor relation
- retry count and correlation metadata

The record exists to bind retries to one session/family/previous token and
must not be inferred from `RefreshToken.idempotencyKeyHash` alone. Exact
schema, key/digest algorithm, retention, cleanup, and encrypted response
escrow are pending technical review. Expiry is a hard bound: stale retries
outside 30 seconds are rejected and revoke the affected token family.

### Role and UserRole

- stable role codes `USER`, `MODERATOR`, `ADMIN`.
- assignment/revoke actors and timestamps.
- role assignments are server-controlled, audited, and never mass-assigned.

### MfaFactor

- AES-256-GCM ciphertext for TOTP secret.
- nonce/IV, AEAD algorithm, key ID/version, confirmed/disabled timestamps.
- `lastAcceptedStep` for replay prevention.
- Access restricted to MFA services and key-management owner.
- Loss requires approved independent MFA reset.

### MfaRecoveryCodeBatch and MfaRecoveryCode

- batch ID, factor/user relation, creation/rotation timestamps.
- per-code HMAC-SHA-256 digest using an independent versioned key.
- digest key reference/version, `usedAt`, and batch invalidation timestamp.
- no raw code storage.
- batch loss/rotation handling is audited; old batch is invalidated atomically.

### MfaResetApproval

- target user/factor, requester, proof reference, two distinct independent
  approver IDs, executor ID, timestamps, expiry, decision, and completion state.
- the requester cannot be either approver
- the executor cannot be the requester or either approver
- identity proof and approval evidence are sensitive and restricted.
- retention follows audit and claim/evidence policy.
- approved reset invalidates the old MFA factor, revokes relevant sessions,
  notifies the user through an approved channel, and requires TOTP
  re-enrollment before ADMIN access
- exact authorization workflow and evidence TTL remain under technical review

### LegacyClaim, Evidence, Reviewer, Appeal

- claim state and target User ID.
- evidence reference only, not unnecessary raw documents.
- independent reviewer and approver IDs.
- appeal reviewer, decision, reason, and timestamps.
- identity changes are held until approval and normal verification.
- evidence is access-restricted and retained only for approved policy.

### AdminBootstrapApproval

- fixed target User ID
- distinct Operator and Approver IDs
- separation enforced so the same person cannot fulfill both roles
- short-lived authorization digest
- target binding
- request, approval, expiry, consumed/invalidated timestamps
- two-person approval and audit reference
- no usable Admin privilege or session until TOTP confirmation
- expired or incomplete authorization is invalidated and requires fresh
  two-person approval

### EmailOutbox

- purpose, user/destination reference, provider state, attempt counts,
  next retry, timestamps, and allowlisted metadata.
- raw verification/reset token is not stored in ordinary outbox content.
- A separate provider acceptance state prevents false delivery claims.

### AuthAuditEvent

- append-oriented event metadata
- actor/target/session/claim/MFA references
- event time and correlation ID
- integrity sequence/hash/chain fields and optional keyed signatures
- 12-month initial retention
- restricted access and access-event logging
- no secrets or unredacted bodies

### SecurityKeyVersion

Design-only concept for independently versioned cryptographic keys. It may
describe key purpose, version, active/retired state, KMS reference, creation
and retirement dates, and rotation/re-encryption status. The key material
must remain outside the database; exact storage, access, and rotation details
are pending technical review.

### AuditIntegrityCheckpoint

Design-only concept representing a verifiable checkpoint over an ordered audit
range. Hash-chain fields identify continuity, but do not prove tamper
resistance by themselves: a writer able to rewrite events or replace a
checkpoint can recompute the chain unless stronger controls and restricted
permissions exist.

Required design controls include protected append/write access, restricted
read/admin access, audit access logging, deletion/reordering/rewrite
prevention, immutable storage or independently controlled checkpoint
publishing, operator separation, and protected checkpoint restoration.
Checkpoint replacement or replay must generate alerts. If keyed signing is
proposed, signing keys and their versions require external KMS management,
separate audit-writing permissions, rotation, and secure verification.
Exact checkpoint implementation remains pending technical review.

Sensitive-field policy must be reviewed before implementation:

| Data                     | Storage                               | Access                    | Rotation/retention            | Loss/tamper impact       |
| ------------------------ | ------------------------------------- | ------------------------- | ----------------------------- | ------------------------ |
| Password                 | Encoded Argon2id hash                 | Auth service              | rehash/change policy          | reset required           |
| TOTP secret              | AES-256-GCM ciphertext                | MFA service/KMS           | key version and re-encryption | MFA reset required       |
| Recovery code            | HMAC-SHA-256 digest                   | MFA service               | batch rotation/use            | invalidate/regenerate    |
| Refresh token            | Digest                                | Auth/session service      | 30-day/consumption/revocation | revoke family            |
| Verification/reset token | Digest                                | Auth service              | purpose expiry/use            | invalidate and reissue   |
| Legacy evidence          | Restricted evidence store/reference   | Reviewer/security only    | approved claim retention      | support review           |
| Bootstrap authorization  | Digest                                | Operator/approval service | short TTL/one use             | fresh approval           |
| Audit                    | Append-only/tamper-resistant metadata | Restricted audit role     | 12 months initially           | integrity alert/incident |

## 7. Synthetic test specification

No fixture or database test is executed here.

### Identity

- NFC/decomposed handle collision.
- Use actual NFC and NFD Arabic text examples with base/combining marks.
- Test Arabic marks after a base letter and reject leading marks, marks after
  digits/separators, bidi controls, and default-ignorable characters.
- Full Unicode casefold collision.
- 3/30/31 code-point boundaries.
- 120-byte display and 256-byte canonical limits.
- Arabic combining marks after base and rejection in prohibited positions.
- `_`/`-` at boundaries and repeated/adjacent separators.
- UTS #39 reserved/confusable candidates.
- No automatic merge/rename.

### Password

- `1024 UTF-8 bytes accepted`; `1025 UTF-8 bytes rejected` without truncation.
- Over-limit input rejects without truncation.
- 15-character minimum.
- Argon2id verify and benchmarked-cost test.
- locally maintained compromised-password match rejects or challenges.

### MFA

- AES-256-GCM valid tag, invalid tag, wrong nonce/tag, wrong key version.
- AAD binds ciphertext to user/factor ID.
- HMAC recovery-code digest and key rotation.
- old recovery batch invalidated atomically.
- password plus TOTP required for regeneration.
- exactly ten recovery codes.
- independent MFA reset requiring independent proof and two approvals.
- Recent MFA at exactly 10 minutes is accepted.
- Recent MFA just before 10 minutes is accepted.
- Recent MFA just after 10 minutes is rejected and requires revalidation.

### Sessions and refresh

- Retry before 30 seconds returns the bounded original rotation result.
- Retry at 30 seconds follows the approved expiry boundary and is tested.
- Retry after 30 seconds is stale; reject and revoke the affected family.
- Concurrent retries with the same operation and stale token have one safe
  result; concurrent refresh operations using the same token have one winner.
- Missing/invalid Idempotency Key revokes affected family.
- PostgreSQL CAS/row-lock concurrent refresh has one winner.
- 30-day absolute lifetime and 7-day idle timeout.
- refresh reuse revokes family but preserves unrelated sessions.
- Redis outage yields fail-closed auth limit/controlled result.
- Redis failure is tested separately for registration, login, verification
  resend, password-reset issuance/confirmation, refresh throttling/session
  controls, legacy claim, Admin bootstrap, and MFA challenge/lockout operations
  that depend on Redis. No security operation silently bypasses Redis.
- current logout affects only current session.
- Logout All affects all sessions.
- no concurrent-session limit is assumed.

### Legacy and bootstrap

- PENDING/UNDER_REVIEW/APPROVED/REJECTED/EXPIRED claim paths.
- Independent reviewer conflict prevented.
- Legacy ADMIN requires two reviewers plus Security Owner.
- Independent appeal reviewer.
- account changes held during review.
- two-person bootstrap Operator/Approver.
- fixed target ID after registration and verified email.
- digest-only one-time authorization.
- no Admin before TOTP.
- incomplete bootstrap invalidation and fresh approval.

### Audit and outbox

- audit 12-month retention rule.
- deletion attempt is denied or separately audited and triggers integrity alert.
- reordering events does not make a different sequence valid.
- rewriting event content invalidates integrity verification.
- replacing/restoring an old or unrelated checkpoint is denied or detected.
- checkpoint replacement, deletion, and signature/key verification failures
  are security-audited.
- tamper detection and restricted audit access logging.
- no secret/token/password/OTP values in logs.
- outbox retries/provider acceptance without false delivery claims.
- email verification and password reset remain purpose-separate.

## 8. Migration preflight design

No database or SQL is used for this design. Future approval requires:

1. sanitized, isolated, owner-verified snapshot
2. aggregate handle canonicalization/collision counts
3. missing/legacy email and credential cohorts
4. existing IDs/timestamps/FKs and migration state
5. collision resolution that does not rename or merge accounts
6. additive migration rehearsal and backup/restore
7. forward-fix plan and rollback limitations

## 9. Unresolved decision register

| Item                                   | Status                                    | Blocker                                     |
| -------------------------------------- | ----------------------------------------- | ------------------------------------------- |
| Display handle storage                 | OWNER DECISION PENDING                    | Schema and preflight display representation |
| Unicode library and UTS #39 versions   | TECHNICAL DETAIL PENDING                  | Canonical implementation reproducibility    |
| Reserved-name registry                 | TECHNICAL DETAIL PENDING                  | Pre-registration validation                 |
| Argon2id benchmark parameters          | TECHNICAL DETAIL PENDING                  | APPROVED policy, benchmark required         |
| KMS product and key rotation runbook   | TECHNICAL DETAIL PENDING                  | TOTP and recovery key implementation        |
| Recovery-code entropy/digest format    | TECHNICAL DETAIL PENDING                  | MFA implementation                          |
| Refresh lost-response derivation       | APPROVED FOR STUDY                        | Independent cryptographic review            |
| Refresh operation record details       | TECHNICAL DETAIL PENDING                  | Retry implementation                        |
| Legacy evidence classes                | TECHNICAL DETAIL PENDING                  | Claim workflow implementation               |
| Legacy reviewer/appeal authorities     | TECHNICAL DETAIL PENDING                  | Authorization and support process           |
| Bootstrap operator/approver identities | TECHNICAL DETAIL PENDING                  | Bootstrap implementation                    |
| Email provider                         | OWNER DECISION PENDING                    | Verification/recovery production readiness  |
| BFF/direct API topology                | OWNER DECISION PENDING/DEPLOYMENT BLOCKER | Domain/topology review                      |
| Exact audit implementation             | TECHNICAL DETAIL PENDING                  | 12-month policy and tamper controls         |

## 10. Implementation blockers

Implementation remains blocked until the reconciliation report is approved,
remaining technical details are resolved, a separately approved schema and
migration plan exists, and deployment/email/KMS decisions are available.

No implementation is authorized by this document.
