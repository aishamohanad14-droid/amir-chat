# AMIR CHAT — Phase 2.2

# Authentication Policy Finalization & Synthetic Test Design

**Status:** Design proposal for owner review. This document does not authorize
implementation, schema changes, migrations, SQL execution, fixture creation, or
database access. Recommendations are not approved policy until the owner
explicitly accepts them.

## 1. Purpose and current evidence

This report resolves design questions for review and describes future
synthetic-only test cases. It is not evidence that authentication exists.

The inspected repository baseline remains:

- `apps/api/prisma/schema.prisma` contains only `User(id, handle,
displayName, createdAt, updatedAt)`, with a unique constraint on the exact
  `handle` field.
- The only checked-in Prisma migration creates that `User` table and unique
  handle index. It contains no seed rows or foreign keys.
- Auth and Users controllers/services are scaffolding without authentication
  behavior.
- The existing isolated PostgreSQL Compose service is available for future
  approved migration work, but this report did not connect to it or inspect its
  contents.

Approved policies in this report supersede any conflicting earlier
recommendations in `PHASE_2_IMPLEMENTATION_PLAN.md`.

## 2. Approved decisions

| Area                 | Approved policy                                                                                                                                                                                |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Login and activation | Login by handle or email; verified email is required before account activation.                                                                                                                |
| Password recovery    | Verified email.                                                                                                                                                                                |
| Roles                | `USER`, `MODERATOR`, `ADMIN`; Admin MFA is mandatory.                                                                                                                                          |
| Legacy accounts      | Secure claim with independent manual review when automated proof is insufficient; every decision is audited.                                                                                   |
| Initial Admin        | Protected one-time bootstrap; no public Admin registration or default Admin password.                                                                                                          |
| Passwords            | Minimum 15 characters; Argon2id hashing.                                                                                                                                                       |
| Handle               | Preserve display spelling; NFC then full Unicode case folding for canonical identity; 3–30 characters; letters, digits, underscore, hyphen; no spaces; database uniqueness on canonical value. |
| Email                | Normalize the domain only; preserve local part exactly and case-sensitively; do not remove dots or plus tags.                                                                                  |
| TOTP                 | SHA-1, six digits, 30-second period, ±1 step; ten one-time recovery codes; replay prevention; encrypted secret with externally managed key.                                                    |
| Sessions             | 10-minute access token; refresh token 30 days; 7-day idle timeout; rotate refresh token on every use; detect reuse; store refresh token digests.                                               |
| Token implementation | RS256 remains provisional; PostgreSQL is authoritative for sessions/revocation; Redis supports distributed throttling/cache; security controls do not silently fail open.                      |
| Browser              | Evaluate Next.js BFF first; final decision waits for deployment/topology review.                                                                                                               |

## 3. Handle canonicalization — recommendations for unresolved details

### 3.1 Length unit and canonical form

**Recommendation:** Define the approved 3–30 length as Unicode code points
(Unicode scalar values), not grapheme clusters. Code-point counting is
deterministic across clients and easier to enforce consistently; grapheme
clusters can vary with Unicode segmentation versions and may contain several
code points. Explain in product copy that a visually perceived character may
contain multiple code points.

For input `h`, calculate:

1. Reject invalid Unicode scalar sequences, controls, and disallowed
   invisible formatting characters.
2. Apply NFC.
3. Validate allowed characters and count the display form using the approved
   code-point rule.
4. Compute canonical identity as `NFC(full_casefold(NFC(h)))` using a pinned
   Unicode data version and one implementation shared by registration, login,
   updates, and migration preflight.
5. Enforce uniqueness on the canonical field with deterministic/binary
   comparison semantics.

Case folding may expand characters, so validate the input length according
to the approved user-facing rule and separately apply a bounded canonical
byte length. **Proposed bound:** at most 120 UTF-8 bytes for the display
handle (30 code points × 4 bytes) and at most 256 bytes for its folded form.
These byte limits are recommendations, not approved policy.

Do not silently trim or rewrite the stored display handle. Decide whether
leading/trailing whitespace is rejected (recommended) rather than trimmed.

### 3.2 Letters, digits, Arabic, and combining marks

The approved “letters and digits” needs a Unicode property definition.
Recommend Unicode general categories `L*` for letters and `Nd` for decimal
digits, with underscore/hyphen as the only punctuation.

Arabic tashkeel and other combining marks are category `M*`, not letters or
digits. Rejecting every mark would prevent legitimate fully vocalized Arabic
handles. **Recommendation:** allow combining marks only after a base letter
within the same grapheme sequence; reject leading marks, isolated marks,
marks after digits/separators, and default-ignorable/bidi-control characters.
Use Unicode normalization and grapheme-aware validation only to check mark
placement; do not use grapheme count for the 3–30 identity limit.

Allow Arabic and Latin scripts, and other scripts through a reviewed
Unicode-property allowlist. Do not equate visually similar characters across
scripts for identity: Unicode case folding does not make Arabic and Latin
letters equivalent. Mixed-script restrictions can harm legitimate names, so
recommend risk checks rather than a blanket ban; block high-risk
mixed-script impersonation of reserved/system names.

### 3.3 Separators and reserved names

The allowed set includes `_` and `-`, but boundary placement is not yet
specified. **Recommendation:** require a letter or digit at both ends; allow
separators internally; reject repeated separators (`__`, `--`, `_-`, `-_`)
unless the owner approves them. This avoids visually confusing or awkward
handles and simplifies normalization.

Maintain a versioned reserved-name registry for product/system identities
(`admin`, `support`, `system`, `root`, brand names, route names, and security
terms). Compare reservations using the same normalized canonical function.
Do not reserve broad ordinary words without product review. Decide whether
reserved names are rejected case-insensitively after case folding and how
future additions affect already registered users.

### 3.4 Confusables

Use Unicode UTS #39 confusable skeleton analysis as a detection signal, not as
a universal equivalence rule. **Recommendation:**

- Reject a candidate whose skeleton impersonates a reserved/system handle.
- For collisions with an existing user, do not automatically reject all
  visually similar multilingual handles; flag according to an approved
  risk policy and provide a safe resolution path.
- Never merge or rename existing users based on skeleton similarity.
- Do not expose the matching account to the registering user; use generic
  conflict responses to reduce enumeration.
- Pin the UTS #39 data version along with the Unicode normalization/casefold
  version.

### 3.5 Unicode version and collision preflight

Record the Unicode version and library/runtime version used to derive every
canonical handle. Treat an upgrade that changes mappings as an identity data
migration: compute candidate values offline, report aggregate collisions,
review changes, and only then consider a controlled rollout. Do not silently
recompute canonical identities at application startup.

Before adding the unique canonical constraint:

1. On a sanitized isolated snapshot, count users and validate original
   handles without returning them.
2. Run the exact pinned canonicalization algorithm over all handles.
3. Group by canonical output and return only collision-group count and
   largest group size. Keep raw values in a restricted local process if
   necessary; never print them in console/report artifacts.
4. Produce a restricted owner-review mapping only if needed for resolution;
   never silently rename, merge, delete, or change account ownership.
5. Apply uniqueness only after explicit resolution and repeat the aggregate
   check.

PostgreSQL `LOWER()` is not Unicode full case folding. It can depend on
collation/locale, does not implement full Unicode case-fold mappings, and may
not match the application’s NFC/casefold rules. Do not use `LOWER(handle)` as
the canonical identity algorithm. Store the computed canonical value and
enforce a unique database constraint on that value.

## 4. Email normalization — recommendations for unresolved details

### 4.1 Domain and IDNA

Normalize only the domain:

1. Parse the address using a maintained, standards-aware parser.
2. Preserve the local-part exactly, including case, dots, and plus tags.
3. Convert the domain using an owner-approved IDNA profile to its canonical
   ASCII A-label form and lowercase that domain.
4. Build the uniqueness key from the exact local-part, separator, and
   canonical domain. Do not case-fold or provider-rewrite the local-part.

**Recommendation:** IDNA2008 with a documented, pinned implementation and
strict validation. Decide whether UTS #46 compatibility processing is needed
for user convenience; if so, specify transitional vs non-transitional
behavior and reject ambiguous/invalid domain input. The profile, Unicode
version, library, and domain validation rules require approval.

### 4.2 SMTPUTF8/EAI

Support for non-ASCII local-parts (SMTPUTF8/EAI) remains undecided.
**Recommendation:** do not accept EAI local-parts until the selected email
provider and the entire verification/recovery delivery path are verified to
support SMTPUTF8. If unsupported, reject them clearly at registration rather
than accepting addresses that cannot receive messages. Internationalized
domains can be supported as IDNA A-labels independently of EAI local-parts.

### 4.3 Local-part case and provider rewrites

The approved policy is exact, case-sensitive local-part preservation. Thus
`User@example.test` and `user@example.test` are distinct canonical addresses,
even though many providers route them to the same mailbox. This can produce
provider-level aliases, duplicate-account attempts, or confusing recovery
behavior. Preserve this policy unless the owner explicitly revises it; never
silently lowercase the local-part.

Dots and plus tags remain significant: `a.b+tag@example.test` is distinct
from `ab@example.test` and `a.b@example.test`. Do not implement Gmail-style
rewrites or provider-specific alias handling.

### 4.4 Pending reservation, expiry, and address change

Recommended invariant: one unique canonical email reservation across both
pending and verified accounts. This prevents races and prevents a second
account from claiming an address while verification is pending. The database
constraint—not a prior application lookup—must arbitrate concurrent requests.

The following operational policies still need owner approval:

- **Pending expiry:** Recommendation is a bounded pending-account
  verification window (for example, seven days), with rate-limited resend.
  Expiry must not imply delivery or verification.
- **Release:** Release an unverified reservation only through a defined,
  auditable expiry/cleanup transition; do not silently free it while a valid
  token or active claim exists. Consider a cooldown before another account can
  reserve it.
- **Change during verification:** Invalidate prior verification tokens
  transactionally and issue a new purpose-bound token for the new canonical
  address. Keep the new address pending until verified. For an already-active
  account, recommended behavior is to retain the old verified address as the
  login/recovery address until the new address is verified, notify the old
  address, and commit the replacement atomically. Decide whether a recent
  password + MFA step-up is required for ADMIN address changes.
- Keep duplicate/pending/conflict responses generic to prevent account
  enumeration.

## 5. TOTP and MFA policy design

### 5.1 Factor storage and encryption keys

Never store a TOTP seed in plaintext. Store authenticated-encryption
ciphertext, nonce/IV, authentication tag (or the chosen AEAD encoding),
algorithm/key identifier, and factor lifecycle timestamps. Keep encryption
keys in an external KMS/secret manager; the database stores only a key
version/reference, not the key.

Key rotation should use versioned keys: new factors encrypt under the current
version; old ciphertext remains decryptable only through a controlled
rotation process. Re-encrypt factors in bounded batches under the new key,
verify integrity, audit completion, then retire the old key only after backup
retention and restore implications are understood. Define emergency key
compromise rotation, access auditing, operator separation, and disaster
recovery before production.

### 5.2 Enrollment, confirmation, and replay prevention

Represent enrollment as pending until a valid TOTP is confirmed. Pending
secrets are encrypted too. Do not permit Admin functions while enrollment is
pending. On confirmation, atomically mark the factor confirmed and record the
accepted time-step.

For each factor, persist `lastAcceptedStep` (or equivalent monotonic counter).
After validating a code within the approved ±1 step window, atomically accept
only if its step is strictly greater than the stored step. A concurrent replay
must have one winner; repeated code in the same time-step is rejected. Define
clock synchronization/monitoring and rate limits for verification attempts.

Parameters are fixed by the owner: SHA-1, six digits, 30 seconds, ±1 step.
Use an audited, maintained TOTP implementation and test exact boundary and
clock-skew behavior before selecting a dependency.

### 5.3 Recovery codes

Generate exactly ten independently random, one-time codes after MFA
confirmation. Display each raw code once; never log or store the raw form.
Because recovery codes should have high entropy, use a keyed digest such as
HMAC-SHA-256 with a separately managed key, or an approved password-hash
construction if codes are low entropy. Store one digest per code, batch ID,
creation time, and `usedAt`; compare in constant time and consume
transactionally. The digest key must be versioned and rotated safely.

Regenerating codes requires recent password plus valid TOTP or an approved
strong recovery process. In one transaction invalidate every unused code in
the previous batch and create a new batch. Audit generation, regeneration,
successful use, failed attempts, and lockout without recording code material.

### 5.4 Session assurance, reset, and auditing

Store MFA assurance on the session, e.g. `mfaVerifiedAt` and method/assurance
level. A user-level `mfaEnabled` flag alone is insufficient. Every Admin API
request must verify current `ADMIN` role, active account/session, and completed
MFA on that session. Use a configured recent-MFA threshold for sensitive
operations; its exact duration remains a decision.

MFA reset must not rely on email password recovery alone. Require independent
identity proof plus dual-control support/security approval, revoke all sessions,
disable the old factor, notify registered channels, and require fresh TOTP
enrollment before Admin access. Define emergency lockout recovery and reviewer
authorization.

Audit enrollment start/confirmation, failed TOTP attempts, replay rejection,
recovery-code issuance/rotation/use, factor disablement, reset request and
approval, session assurance, and bootstrap-related MFA events. Keep secrets,
codes, tokens, full request bodies, and seed ciphertext out of routine logs.
Define event retention, access controls, integrity protection, and deletion
policy.

## 6. Refresh-token concurrency and lost responses

### 6.1 Required baseline

Store only a cryptographic digest of each high-entropy refresh token. Persist
session/family identifiers, issue/expiry/consumption/revocation timestamps,
and successor lineage. PostgreSQL is authoritative. On rotation, atomically
compare-and-swap the current token from unused to consumed and create exactly
one successor in the same transaction. The 30-day expiry and 7-day idle
timeout must both be checked and enforced.

### 6.2 Two simultaneous requests

Two requests with the same current token must not both rotate successfully.
Serialize by row lock or conditional update:

- Exactly one request wins and creates the successor.
- A second request with the same rotation-operation ID may receive the same
  result through the bounded idempotency mechanism below.
- A second request with a different operation ID is suspicious reuse; reject
  it and apply the approved family/session revocation response.

Clients must also use single-flight refresh so multiple API failures in one
process do not independently submit the same token. Client single-flight is
helpful but is not a substitute for server-side concurrency control.

### 6.3 Lost response and bounded idempotent retry

A common failure is: server commits rotation, response is lost, and the
legitimate client retries with the old token. Treating every retry as theft
logs out legitimate users; accepting old tokens indefinitely enables replay.

**Recommended balance, subject to owner approval:**

1. Require a cryptographically random per-rotation idempotency key generated
   by the client and reused only for retries of that exact rotation request.
2. Persist only a digest of the idempotency key, bound to the consumed token
   and session, plus a short retry deadline (proposed 30–60 seconds).
3. To preserve the approved digest-only refresh-token storage rule, consider
   deriving the successor deterministically with a keyed PRF (for example,
   HMAC-SHA-256 under a dedicated external secret key) over the presented old
   token, idempotency key, session ID, and rotation generation. The same
   accepted retry can then reproduce the same successor without persisting
   its raw or encrypted value. Store the key version with the rotation record
   and retain that derivation key through the retry window. The PRF design,
   domain separation, key rotation, and cryptographic review require approval.
4. A retry with the same old token and same key inside the window returns the
   same rotation result; it must not create another successor. The old token
   digest, idempotency-key digest, and accepted successor digest must be
   checked transactionally.
5. Old-token reuse with a different/missing idempotency key or after the
   window is rejected as reuse and revokes the affected session/family.
6. If deterministic reproduction is not approved or cannot be safely
   implemented, fail closed: invalidate that session and require
   reauthentication after ambiguous response loss. Do not create an
   unbounded grace period.

The idempotency key is not a replacement credential; it must be random,
short-lived, bound to the session/token, protected in transit, and excluded
from logs. An alternative is to cache an encrypted successor response for a
short period, but this conflicts with a strict interpretation of
“refresh-token digests only” at rest and adds key-management/breach impact.
Do not use that alternative without explicit owner approval.

### 6.4 Reuse response scope

**Recommendation:** revoke the affected session and its entire refresh-token
family first, preserving other devices. Emit a high-severity audit/security
event and notify the user. Revoke every account session only when additional
evidence indicates broader account compromise or after owner-approved
incident policy. Define whether the user is forced to reset the password.

Owner approval is required for the retry-window duration, deterministic
successor derivation and its external key lifecycle (or an explicit encrypted
response-cache exception), behavior after missing/invalid idempotency keys,
session-vs-account-wide revocation, and notification/password-reset policy.

### 6.5 Absolute session lifetime

The approved 30-day refresh-token lifetime and 7-day idle timeout do not by
themselves establish whether each rotation may extend a session indefinitely.
**Recommendation:** give each session a fixed absolute expiry no later than
30 days after creation, while enforcing the 7-day idle timeout; rotation
reissues a token only until that session expiry. This makes the 30-day limit a
maximum session lifetime rather than a sliding token expiry. Alternatively,
the owner may intend each rotated token to receive a fresh 30-day lifetime,
which permits a continuously active session to last indefinitely. Explicitly
approve which interpretation applies and what clock starts the 30-day period.

## 7. Legacy account claim workflow

### 7.1 States and transitions

Proposed states:

| State          | Meaning                                                                                                                  |
| -------------- | ------------------------------------------------------------------------------------------------------------------------ |
| `PENDING`      | Claim requested; candidate identified, but evidence has not been reviewed.                                               |
| `UNDER_REVIEW` | Evidence is being assessed by an authorized reviewer independent of the claimant/requesting user.                        |
| `APPROVED`     | Ownership evidence was accepted; user may proceed to bind and verify a new email and set a password under normal policy. |
| `REJECTED`     | Evidence was insufficient, contradictory, or fraudulent; no identity/contact changes occur.                              |
| `EXPIRED`      | Request or evidence window expired; no account changes occur. A new request remains rate-limited.                        |

All transitions require actor, timestamp, reason code, correlation ID, and
audit event. Approval does not itself mark a new email verified or create an
authenticated session. Those require the ordinary verification and
activation flow. Claim must preserve User ID and display handle.

### 7.2 Evidence, review, and safeguards

Do not treat a public handle or knowledge of public profile details as proof.
Potential evidence classes for owner approval include control of a trusted
historical verified channel, a pre-existing non-public account recovery
credential, or corroborating records held before the claim request. Do not
accept a newly supplied email, self-asserted information, or easily scraped
public facts by themselves. Evidence types and sufficiency thresholds must be
defined against actual historical data; no evidence is assumed to exist.

Reviewer requirements:

- Reviewer has a dedicated least-privilege claim-review capability, distinct
  from ordinary Admin access; cannot alter roles or directly change the
  account’s email/password.
- Reviewer must be different from claimant and request initiator. High-risk
  claims (including any legacy account with Admin role) require two
  independent reviewers and security-owner approval.
- Record evidence type and decision rationale codes, not unnecessary document
  contents. If documents are unavoidable, use restricted encrypted evidence
  storage, access logging, explicit retention/deletion, and no routine
  application logs.
- Provide appeal with a different reviewer; appeals cannot bypass proof.
- Rate-limit by IP, target account, and requester; use generic public responses
  to reduce account enumeration.
- Enforce one active claim per User ID transactionally; serialize concurrent
  claims and make completion one-time.
- Notify previously verified channels where available, without disclosing
  sensitive evidence or enabling an attacker to cancel a legitimate claim
  without verification.

Owner decisions remain: acceptable evidence classes, reviewer roles and
training, dual-control thresholds, appeal process, evidence retention,
notification rules, and account lock/hold behavior while claim is pending.

## 8. Initial Admin bootstrap

No Admin account is created by this design. Recommended operational control:

1. Owner/security approves a named bootstrap operator and a separate
   approver; neither is the target account. Two-person approval is required.
2. Identify the target by immutable existing User ID, not a mutable handle
   alone. The target must already complete ordinary registration/legacy claim,
   set a password, and verify an email through the normal provider flow.
3. Use a one-time, short-lived, narrowly scoped bootstrap authorization
   delivered through an approved secret-management channel. Persist only a
   digest, bind it to target ID and operation, and consume it atomically.
   Never place it in source, shell history, chat, logs, or a committed file.
4. Grant only `ADMIN`; do not create a default password or public route.
   Bootstrap must not bypass account activation, password policy, MFA, or
   authorization guards.
5. Require TOTP enrollment and successful confirmation before any Admin
   function or privileged Admin session is available. If enrollment does not
   complete before the approved deadline, revoke bootstrap authorization and
   leave the account without usable Admin access.
6. Record request, approvals, target ID, grant/revocation, MFA enrollment,
   operator/reviewer IDs, timestamps, and outcome in protected audit events.
   Never log one-time authorization, password, TOTP secret/code, or recovery
   codes.
7. Make execution idempotent and concurrency-safe: a unique bootstrap
   operation ID/ledger permits at most one successful consumption. Re-running
   must report already consumed without granting another account.
8. On failure, revoke the one-time authorization, remove/disable any
   incomplete privileged grant in a controlled transaction, preserve audit
   evidence, notify approvers, and require a new dual-approved bootstrap.
   Define recovery if the bootstrap operator or target is unavailable.

The operator identities, approval channel, authorization TTL, target
eligibility, and recovery/rollback owner need explicit approval.

## 9. Future synthetic test design — no fixtures created

Use only synthetic IDs (`test-user-*`) and reserved domain `example.test`.
Never use real email addresses, real passwords, production IDs, reusable
tokens, or a real TOTP seed. Tests should assert status/results and aggregate
database effects without logging secret values.

| Test family                | Proposed synthetic cases and expected property                                                                                                                                                                        |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Exact handles              | Create `Test_Handle-1`; attempt exact duplicate. Application validation and database unique constraint both reject the duplicate; no second account is created.                                                       |
| Full casefold              | `Straße_7` and `STRASSE_7` produce the same canonical key under full case folding; second registration conflicts.                                                                                                     |
| NFC collision              | Precomposed `Café_1` and decomposed `Cafe\u0301_1` canonicalize to one identity; confirm display spelling of the accepted account is preserved.                                                                       |
| Arabic marks               | Arabic base letters with approved combining marks; test mark after base, leading isolated mark rejection, marks after separator/digit rejection, and NFC-equivalent input. Exact allowed mark policy remains pending. |
| Arabic and Latin           | Valid Arabic handle and valid Latin handle coexist; no transliteration collision is invented. Test mixed-script candidate under the approved confusable policy.                                                       |
| Confusables                | Latin `paypal` vs candidate containing Cyrillic `а`; reserved-name skeleton collision is rejected or routed to safe generic conflict. Do not leak the reserved/existing owner.                                        |
| Length                     | 2 code points rejected; 3 accepted; 30 accepted; 31 rejected. Include multi-code-point grapheme and casefold expansion to prove documented counting rule.                                                             |
| UTF-8 limits               | Test largest approved byte-length handles and reject over-limit input before DB write; blocked until byte cap is approved.                                                                                            |
| Separators and punctuation | Leading/trailing `_`/`-`, repeated separator combinations, spaces, period, slash, emoji, controls, bidi controls, and zero-width characters tested against approved grammar.                                          |
| Reserved names             | Reserved handle rejected independent of case; Unicode confusable reserved candidate follows approved UTS #39 rule; generic response avoids account enumeration.                                                       |
| Email domain normalization | `User@EXAMPLE.TEST` and `User@example.test` collide as same canonical email.                                                                                                                                          |
| Email local-part case      | `User@example.test` and `user@example.test` remain distinct per approved case-sensitive local-part rule.                                                                                                              |
| Email aliases              | `a.b+tag@example.test`, `ab@example.test`, and `a.b@example.test` remain distinct; no provider rewrite occurs.                                                                                                        |
| IDNA/EAI                   | Unicode domain and A-label equivalence tested per approved IDNA profile; non-ASCII local-part accepted/rejected according to SMTPUTF8 decision.                                                                       |
| Pending verification       | Pending account reserves canonical email; no login/session before verification; token expiry does not falsely mark delivered or verified; resend is rate-limited.                                                     |
| Email changes              | Change during pending verification invalidates previous token; active account retains old verified email until new address is verified; simultaneous address claims have one winner.                                  |
| Legacy states              | PENDING → UNDER_REVIEW → APPROVED/REJECTED/EXPIRED; approved claim still requires normal email verification/password setup; failed/missing evidence cannot alter email or credentials.                                |
| Claim controls             | Same reviewer/claimant rejected; dual-review requirement for privileged legacy account; appeal assigned to independent reviewer; concurrent claim completion has one winner.                                          |
| Refresh concurrency        | Two concurrent requests with same token/key produce at most one rotation and idempotent same result inside approved retry window; different keys trigger approved reuse response.                                     |
| Refresh lost response      | Commit rotation, drop response, retry with same key within window returns same successor; retry after window is rejected and revokes agreed scope.                                                                    |
| Refresh theft/reuse        | Old token with absent/different key, consumed token outside window, revoked token, expired token, or token from another family fails; raw refresh values are not stored.                                              |
| TOTP configuration         | SHA-1, six digits, 30 seconds, ±1-step boundary accepted; outside-window and malformed code rejected; attempts are rate-limited.                                                                                      |
| TOTP replay                | Accept one valid time-step once; reject same step again, including parallel submissions; accept a later step only after atomic monotonic update.                                                                      |
| Recovery codes             | Exactly ten generated; raw values shown once; hash-only persistence; one successful use; duplicate/replay and cross-user use rejected; batch rotation invalidates old unused codes.                                   |
| MFA reset                  | Email password reset alone insufficient; unauthorized reviewer, same-person request/review, missing dual approval, and reset while bootstrap incomplete are rejected.                                                 |
| Admin bootstrap            | Unapproved, expired, wrong-target, replayed, and concurrent bootstrap operations fail; successful grant is unusable until TOTP confirmation; no default password/public route.                                        |
| Audit                      | Every claim decision, MFA lifecycle event, role grant, and bootstrap attempt produces allowlisted audit metadata; tests assert secret values never appear in audit/log output.                                        |

These are test cases to implement after approval, not current test results.

## 10. Migration readiness and read-only preflight design

Do not assume the database is empty. The checked-in migration only proves
what it creates for a clean database; it does not establish current deployed
row counts or applied migration state. Run preflight only against a separately
verified, sanitized, isolated snapshot after owner approval. No SQL or
database access was performed for this report.

Before schema changes, prepare aggregate-only checks for:

1. **Population and nulls:** total User rows; null/invalid IDs, handles,
   display names, and timestamps. Do not print row data.
2. **Handle canonicalization:** compute exact approved NFC/full-casefold
   values using the pinned Unicode implementation; report collision group
   count and largest group size only. PostgreSQL `LOWER()` is not an
   acceptable substitute.
3. **Email uniqueness:** if email fields exist in a future baseline, count
   nulls and canonical duplicate groups under domain-only normalization and
   exact local-part preservation. Do not print addresses. Never infer
   `emailVerifiedAt` from historical presence.
4. **Missing email/legacy cohorts:** count users without email and users
   without credential/proof data, aggregate by safe status only. Keep these
   accounts eligible for claim/manual review; do not invent email or password.
5. **Identity preservation:** record aggregate row counts and a restricted,
   non-exported checksum/mapping of immutable User IDs and display handles
   before/after rehearsal. Never rename, merge, delete, or reassign records.
6. **Timestamps:** inspect nullability, precision, time-zone assumptions,
   default behavior, and chronology anomalies as counts only. Preserve
   existing timestamps; define UTC and expiry semantics before adding
   security deadlines.
7. **Relations:** enumerate foreign keys and dependent row counts from
   catalog metadata and `COUNT(*)` only. Confirm delete/update actions before
   choosing FK behavior; do not cascade-delete identities or audit history by
   default.
8. **Constraints/indexes:** inventory existing constraint/index names and
   validity; check exact-handle uniqueness, proposed canonical unique index
   names, null behavior, and duplicate/collision groups before DDL.
9. **Migration state:** inspect `_prisma_migrations` metadata for completed,
   failed, or rolled-back migrations without printing logs or error details.
   Compare with checked-in migration files, but do not assume files equal the
   target’s applied state.
10. **Rollback and forward-fix:** rehearse on a disposable snapshot. Before
    identity data is written, rollback may be possible if explicitly tested.
    After credentials/tokens/roles/claims are written, prefer a reviewed
    forward-fix or restore from a verified backup; dropping new tables or
    columns may destroy authentication evidence. Validate backup restoration
    before the migration rehearsal.

Return aggregate results only. Keep any collision-resolution mapping in a
restricted review channel separate from general reports. No collision may be
resolved by silent rename, merge, deletion, or automatic verification.

## 11. Unresolved decisions requiring explicit owner approval

### Handle

1. Confirm code points as the 3–30 length unit rather than grapheme clusters.
2. Approve combining-mark placement rules and Unicode category/script policy.
3. Approve UTF-8 byte limit for input and canonical casefold output.
4. Decide leading/trailing and repeated underscore/hyphen policy.
5. Approve reserved-name registry ownership/update behavior.
6. Approve UTS #39 confusable response: reject, review, or allow for
   non-reserved existing handles.
7. Approve pinned Unicode and UTS #39 versions and upgrade procedure.
8. Approve whitespace handling and invalid/invisible character policy.

### Email

9. Approve IDNA2008 vs UTS #46 processing profile and implementation/version.
10. Decide SMTPUTF8/EAI support based on the selected email provider.
11. Confirm case-sensitive local-part uniqueness despite provider aliasing.
12. Approve pending reservation expiry, release, and cooldown rules.
13. Approve email-change behavior, old-address notifications, and Admin
    step-up requirements.
14. Approve provider/domain verification, cost, credentials owner, and
    deliverability/failure operations before real recovery is production-ready.

### TOTP, sessions, and recovery

15. Approve AEAD algorithm, KMS/secret manager, key owners, rotation cadence,
    emergency rotation, and backup/restore access.
16. Approve recovery-code entropy/format, digest key, rotation policy,
    notifications, and Admin reset dual-control process.
17. Approve recent-MFA duration for sensitive actions and MFA recovery
    staffing.
18. Approve refresh idempotency retry window, deterministic successor
    derivation and key lifecycle (or a narrowly scoped encrypted-response
    exception), behavior for lost responses if neither is approved, reuse
    revocation scope, and incident notification/password-reset policy.
19. Clarify whether the 30-day refresh lifetime is a fixed absolute session
    cap or a sliding per-token lifetime; approve simultaneous-session limits
    and any client-specific refresh behavior while retaining the 7-day idle
    timeout.

### Legacy claim and Admin bootstrap

20. Approve evidence classes, sufficiency thresholds, manual reviewer roles,
    independent/dual review criteria, appeals, evidence retention, and
    notifications.
21. Approve bootstrap operator and independent approver identities/process,
    target eligibility, authorization channel/TTL, audit retention, and
    failure recovery.

### Cross-cutting

22. Approve Argon2id parameters and the local compromised-password screening
    source/update process; the 15-character minimum itself is approved.
23. Approve audit event retention, access, integrity, deletion, and incident
    review policy.
24. Confirm Direct API cookie fallback details only after deployment
    topology review; BFF remains the first option to evaluate.

## 12. Recommendation and next gated task

Recommended next task: owner reviews and explicitly accepts/rejects the
recommendations and decisions in section 11. After that, prepare a reviewed
schema design and synthetic test specification. Only then, under separate
implementation approval, run aggregate preflight on a verified sanitized
snapshot and rehearse additive migration on a disposable copy.

No schema, migration, SQL, fixtures, account, Docker resource, or database
connection was created or used for this report. No dependencies were installed
and no source/configuration files were modified.
