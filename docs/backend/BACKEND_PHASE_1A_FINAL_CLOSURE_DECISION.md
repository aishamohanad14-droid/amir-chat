# AMIR CHAT - Backend Phase 1A Final Closure Decision

**Audit mode:** Read-only

## 1. Executive Summary

F1, F2, and F4 have implementation and test evidence:

- F1: **FIXED AND VERIFIED**
- F2: **FIXED AND VERIFIED**
- F4: **FIXED AND VERIFIED**

F3 remains only partially bounded. The shared promise is HTTP-facing:

- Prisma and Redis underlying promises are not replaced or cancelled.
- A 3-second HTTP timeout cannot prove underlying settlement.
- A permanently unresolved operation can leave that dependency repeatedly
  redispatchable because no slot or pending-operation counter is retained.
- No strict maximum pending operation count is present.

Lockfile provenance is unverified:

- current size: 319928 bytes
- current SHA-256:
  `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`
- no trusted earlier lockfile content hash was found
- a prior 317463-byte size alone does not prove content modification

Final decision:

# CONDITIONAL PASS - USER DECISIONS REQUIRED

Closure requires an explicit F3 design acceptance and a trusted lockfile
baseline. No implementation or source change was made during this review.

## 2. F3 - Strict Bounded Readiness Analysis

### 2.1 Shared promise ownership

In `apps/api/src/app.service.ts`, `readinessCheckInFlight` stores the promise
created by `runReadinessCheck()`:

- `runReadinessCheck()` calls Prisma `$queryRaw` for PostgreSQL.
- `runReadinessCheck()` calls Redis `ping()`.
- `withTimeout()` wraps those originals with a 3-second `Promise.race`.

Therefore, the shared promise represents the HTTP-facing combined readiness
workflow, not a tracked/cancellable original operation.

Evidence:

- `readinessCheckInFlight` and cache:
  `apps/api/src/app.service.ts:13-44`
- dependency operations:
  `apps/api/src/app.service.ts:46-73`
- `Promise.race` timeout:
  `apps/api/src/app.service.ts:82-94`

### 2.2 Timeout and underlying settlement

After 3 seconds:

1. `Promise.race` rejects/throws to `runReadinessCheck()`.
2. The dependency is recorded unavailable.
3. The shared HTTP-facing promise completes.
4. `readinessCheckInFlight` clears.
5. The original Prisma/Redis promise is not cancelled or aborted.

The underlying operation's settlement may occur later, but the service does
not track it to release a slot. It does not have a slot.

### 2.3 Answering the boundedness questions

1. **Does the shared promise represent original dependency operations or only
   HTTP-facing timeout?** HTTP-facing combined workflow only; original work
   remains untracked after timeout.
2. **Can another request start work after timeout while the previous operation
   is pending?** Yes. Cache expires after 250 ms, in-flight clears after the
   HTTP-facing workflow completes, and no underlying slot remains occupied.
3. **Can repeated requests create unbounded unresolved operations?** Yes,
   there is no strict finite cap. A permanently pending operation can be left
   behind and another request can start another operation.
4. **Does the 250 ms cache prevent accumulation?** It reduces repeated requests
   only for 250 ms after a completed HTTP-facing check. It does not prevent
   accumulation over repeated timeout intervals.
5. **Maximum underlying pending operations per dependency?** No strict bound.
6. **Recovery if an operation never settles?** The HTTP result can recover for
   later new requests if PostgreSQL/Redis themselves become healthy, but a
   specific permanently unresolved operation never establishes a settlement and
   must not be declared cancelled.

### 2.4 Independent dependency behavior

PostgreSQL and Redis are checked independently but sequentially in
`runReadinessCheck()`:

- PostgreSQL timeout consumes up to 3 seconds.
- Redis ping is then evaluated.
- A stuck PostgreSQL operation does not stop Redis.
- A stuck Redis operation does not prevent PostgreSQL.

There is no explicit PostgreSQL or Redis pending-operation counter, and each
dependency may accumulate operations independently.

### 2.5 Unit evidence

Existing unit tests in
`apps/api/src/app.service.spec.ts` verify:

- normal resolution
- PostgreSQL rejection
- Redis rejection
- never-resolving Prisma dependency
- concurrent sharing
- recovery after degraded state

The never-resolve test proves an HTTP-facing degraded result. It does not prove
underlying cancellation or a strict pending-operation maximum.

### 2.6 Recommended design

Minimum safe design:

- add two independent states:
  `postgresCheckSlot` and `redisCheckSlot`
- each state is EMPTY or one current underlying promise
- start only if EMPTY
- timeout can mark HTTP result degraded but must leave slot OCCUPIED
- release slot only in genuine resolve/reject settlement
- cache completed HTTP-facing results separately
- for Redis/PostgreSQL stuck slots, return degraded without starting another
  underlying operation
- do not claim cancellation

A per-dependency circuit breaker may be added later, but the first safe bound
is one underlying operation per dependency.

Do not implement this design in this audit.

## 3. Scope Deviation Analysis

### 3.1 `apps/api/src/app.controller.ts`

Changed symbols:

- Swagger decorators for root, health, liveness, readiness, 500/503 responses
- readiness 503 passthrough behavior retained
- no endpoint or HTTP route was created by the change

Authorization classification:

- **REQUIRES TECHNICAL PRESERVATION - SUBJECT TO APPROVAL**

Technical necessity:

- F4 runtime Swagger can be satisfied with checked-in OpenAPI alone.
- Removing Swagger decorators would reduce runtime/checked-in agreement.
- The HTTP behavior change is not necessary for F1-F3.

### 3.2 `packages/shared-types/src/index.ts`

Changed symbols:

- `ApiErrorEnvelope`
- `ValidationErrorDetail`
- `LivenessResponse`
- `ReadinessResponse`

Authorization classification:

- **REQUIRES EXPLICIT USER ACCEPTANCE**

Technical necessity:

- F4 could be completed with OpenAPI-only changes.
- The shared types improve consistency for Web/Admin/other TypeScript clients,
  but they are not runtime API requirements.

No auth, product, session, role, payment, or MFA contract was added.

## 4. Lockfile Provenance

Current evidence:

- current size: 319928 bytes
- current SHA-256:
  `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`
- prior recorded size: 317463 bytes
- no earlier trusted lockfile content hash found
- no trusted Git artifact or owner baseline found

The workspace has:

- root `package.json`
- `apps/api/package.json`
- `pnpm-workspace.yaml`
- no `.git` directory

No dependency-resolution modification was proven. No install/update command was
approved or executed for this review.

Classification:

- **CONTENT PROVENANCE UNVERIFIED**

Safest trusted-baseline process:

1. Obtain a trusted lockfile copy or SHA-256 from source control or the owner.
2. Compare it to the current SHA-256 without modifying the file.
3. If it differs, review a lockfile diff outside this implementation scope.
4. Do not regenerate or restore based on timestamps alone.

## 5. F1/F2/F4 Status Confirmation

No new evidence contradicts:

- F1: **FIXED AND VERIFIED**
- F2: **FIXED AND VERIFIED**
- F4: **FIXED AND VERIFIED**

Test evidence remains:

- F1 query-secret path test
- F2 malicious/nested/oversized validation tests
- OpenAPI 503/500/validation contract tests
- mocked Prisma/Redis test providers

No real database or Redis connection was used in this review.

## 6. Existing Test Evidence

The implementation report and closure audit record:

- build exit 0
- lint exit 0
- unit 30 passed
- E2E 12 passed

This review did not rerun tests. Test conclusions rely on prior recorded
evidence and direct source/test inspection.

## 7. Remaining Decisions

1. Approve or reject per-dependency bounded readiness tracking.
2. Approve or reject retaining `app.controller.ts` Swagger decorators.
3. Approve or reject retaining shared-types contract additions.
4. Provide a trusted lockfile baseline or owner attestation.

## 8. Final Recommendation

F1, F2, and F4 can remain verified.

F3 is not strictly bounded until per-dependency unresolved slots are
implemented and tested.

Final decision:

# CONDITIONAL PASS - USER DECISIONS REQUIRED

No implementation or source change was made by this audit.
