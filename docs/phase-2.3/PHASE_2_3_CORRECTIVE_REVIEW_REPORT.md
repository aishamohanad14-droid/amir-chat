# AMIR CHAT — Phase 2.3 Corrective Review Report

## 1. Discrepancies discovered

The prior Phase 2.3 report incorrectly described Gates C and D as unavailable
or unknown. It also treated approved password/TOTP/session/claim details as
open recommendations. Specific discrepancies were:

1. Password maximum was ambiguous or proposed as a code-point limit instead of
   the approved 1024 UTF-8-byte maximum.
2. TOTP encryption, key management, and recovery-code digests were not fully
   reconciled to AES-256-GCM and HMAC-SHA-256.
3. MFA reset and recovery-code regeneration approvals were incomplete.
4. Refresh lifetime, absolute session lifetime, idle timeout, retry window,
   reuse scope, and logout semantics were not consolidated consistently.
5. Redis fail-open wording was not replaced with a fail-closed requirement.
6. Legacy claim, independent review, dual review, appeal, and Admin bootstrap
   were not restored as approved policies.
7. Audit retention and tamper controls were missing or described as future
   recommendations rather than approved requirements.
8. Outbox, BFF evaluation, and email-provider status were not separated
   correctly.
9. The sensitive data model lacked versioned HMAC/MFA key references, refresh
   families, idempotency records, bootstrap approvals, claim evidence, and
   audit integrity metadata.

## 2. Corrections applied

All approved Gates A-D are restated in
`docs/phase-2.3/PHASE_2_3_CONSOLIDATED_AUTH_SCHEMA_TEST_SPEC.md`.

Corrections include:

- Approved policies now use the `APPROVED POLICY` status.
- HMAC successor derivation is marked `APPROVED FOR STUDY` and not implemented.
- Implementation specifics use `TECHNICAL DETAIL PENDING`.
- Unselected dependencies/topology use `OWNER DECISION PENDING`.
- Implementation prerequisites use `IMPLEMENTATION BLOCKED`.
- Gate C/D are no longer labeled UNKNOWN.
- The only unresolved Gate A item is Display Handle storage representation.

## 3. Approved decisions restored

### Gate A

NFC, full Unicode case folding, 3–30 code points, internal-only separators,
no repeated/adjacent separators, combining-mark placement, 120-byte display
limit, 256-byte canonical limit, reserved names, UTS #39, Unicode pinning,
and no automatic merge/rename.

### Gate B

15-character minimum, 1024-byte maximum, Argon2id, TOTP SHA-1/6 digits/30
seconds/±1 step, ten recovery codes, AES-256-GCM TOTP secrets, external key
management, versioned gradual re-encryption, HMAC-SHA-256 recovery digests,
password+TOTP regeneration, atomic old-batch invalidation, independent-proof
plus two-approval MFA reset, 10-minute recent MFA, and ADMIN-only MFA mandate.

### Gate C

10-minute access token, 30-day refresh token, 30-day absolute session,
7-day idle timeout, per-use refresh rotation, opaque digest-only refresh
tokens, PostgreSQL authority, Redis non-authority/fail closed, provisional
RS256, 30-second retry, concurrent CAS/row lock, stale missing/invalid key
rejection plus family revocation, session listing/revocation, current-session
logout, separate Logout All, and family-only refresh reuse revocation.

### Gate D

Trusted non-public historical evidence, independent claim review, dual
review/Security Owner for legacy Admin claims, independent appeal review,
held identity/account changes, two-person bootstrap, fixed target User ID,
digest-only short-lived bootstrap authorization, TOTP before privileges,
fresh approval after incomplete bootstrap, 12-month audit retention,
tamper-resistant restricted audit, no secret logging, BFF-first evaluation,
pending email provider, and transactional outbox.

## 4. Remaining unresolved items

- Display Handle storage representation.
- Unicode and UTS #39 library/version selection.
- Reserved-name registry ownership.
- Exact Argon2id benchmark parameters.
- KMS provider and rotation runbook.
- Recovery-code format/entropy and HMAC key lifecycle.
- Refresh HMAC successor implementation and independent cryptographic review.
- Refresh idempotency record details.
- Legacy evidence classes and reviewer/support authorities.
- Bootstrap identities/authorization delivery/recovery.
- Email provider and delivery operations.
- BFF/direct API final topology.
- Exact audit integrity implementation.

These are not reopenings of approved policy.

## 5. Synthetic tests restored

The consolidated document links approved policies to synthetic tests:

- 1024 UTF-8 password-byte boundary
- AES-256-GCM valid/invalid tag and wrong nonce/key
- TOTP AAD user/factor binding
- recovery-code HMAC key rotation and batch invalidation
- 10-minute recent-MFA boundary
- two-person Admin bootstrap and Security Owner legacy/Admin approval
- independent appeal reviewer
- 12-month audit retention
- 30-second refresh retry and stale-key revocation
- absolute 30-day session and 7-day idle expiration
- Redis fail-closed behavior
- session-only logout and separate Logout All
- unrelated-session preservation after refresh reuse

Additional handle, email, claim, MFA replay, audit, and outbox cases are
included in the consolidated specification.

## 6. Approved-policy coverage

Coverage is complete at the documentation level for Gates A-D. The only
policy still not represented by an approved implementation detail is the
display Handle storage representation. It is explicitly marked pending.

No owner-approved Gate was converted to UNKNOWN or replaced with a
recommendation.

## 7. Remaining risks

- Canonical Unicode implementation and versioning can cause collision or
  migration drift.
- AES-256-GCM requires correct nonce/Tag/AAD and external key lifecycle.
- Recovery-code digest key loss or rotation can block reset/recovery.
- Refresh lost-response handling can trade usability against replay detection.
- Claim evidence and support review may be operationally weak if authority or
  retention is not approved.
- Bootstrap can become a privilege bypass if TOTP or two-person controls fail.
- Redis fail-closed behavior can reduce availability but must not silently
  fail open.
- Audit immutability and access logging require a controlled implementation.
- BFF is preferred for study, but deployment topology remains unresolved.

## 8. Modified files

Only these files were created under `docs/phase-2.3/`:

- `docs/phase-2.3/PHASE_2_3_CONSOLIDATED_AUTH_SCHEMA_TEST_SPEC.md`
- `docs/phase-2.3/PHASE_2_3_CORRECTIVE_REVIEW_REPORT.md`

No file outside `docs/phase-2.3/` was modified.

## 9. Explicit safety confirmation

- No Source Code, Prisma schema, SQL, or migration was modified.
- No database was connected or queried.
- No Prisma command or test that requires a database was run.
- No Docker resource, dependency, package, secret, or `.env` file was changed
  or read.
- No implementation or Phase 2.4 work was started.
