# AMIR CHAT - Backend Phase 1A Security Audit Report

**Audit mode:** Read-only

## 1. Executive Summary

Phase 1A provides a functional foundation for configuration validation,
correlation IDs, CORS, an exception envelope, liveness/readiness, Swagger,
shared contracts, and mocked tests. The implementation passed build, lint,
unit tests, and E2E tests.

No critical or high-severity security vulnerability was confirmed.

The audit identified one MEDIUM and two LOW observations:

1. Error `path` uses `originalUrl`, which can include query parameters.
2. Validation errors may copy implementation-facing `message` values supplied
   by an exception; arbitrary nested values are not independently allowlisted.
3. Readiness timeout stops HTTP waiting but does not cancel the underlying
   Prisma or Redis operation.
4. OpenAPI defines the error envelope component but does not attach it to
   endpoint error responses.

Final decision:

# CONDITIONAL PASS - REMEDIATION REQUIRED

Phase 1A can proceed to close only after the MEDIUM query-path exposure and
validation-values boundary are corrected. The LOW readiness/OpenAPI items
should be remedied before authentication work.

## 2. Audit Scope and Restrictions

Inspected:

- Phase 1A plan/report/baseline
- Nest application bootstrap and module composition
- environment validation and CORS
- exception filter
- correlation middleware
- liveness/readiness
- test safety setup and Vitest configurations
- runtime/checked-in OpenAPI
- package/Prisma/Compose metadata

Not performed:

- source modification
- dependency install/update
- package/lockfile modification
- database or Redis connection
- SQL, Prisma, migration, or seed
- Docker/container/network/volume operation
- real environment secret inspection
- authentication implementation

## 3. Files Inspected

- `apps/api/src/config/environment.validation.ts`
- `apps/api/src/config/cors.policy.ts`
- `apps/api/src/main.ts`
- `apps/api/src/app.module.ts`
- `apps/api/src/common/middleware/correlation-id.middleware.ts`
- `apps/api/src/common/filters/http-exception.filter.ts`
- `apps/api/src/app.service.ts`
- `apps/api/src/app.controller.ts`
- `apps/api/test/test-safety.setup.ts`
- `apps/api/test/app.e2e-spec.ts`
- `apps/api/test/openapi.contract.e2e-spec.ts`
- `apps/api/vitest.config.ts`
- `apps/api/vitest.config.e2e.ts`
- `docs/openapi.yaml`
- `apps/api/package.json`
- `apps/api/prisma/schema.prisma`
- `infrastructure/docker/compose.yaml`
- `infrastructure/docker/compose.phase2-test.yaml`
- `.env.example`
- Phase 1A plan/report/baseline

## 4. Environment Validation

### Findings

- Unknown `NODE_ENV` values are rejected at
  `apps/api/src/config/environment.validation.ts:45-47`.
- Invalid ports are rejected at lines 24-32.
- Production requires CORS, Database, and Redis values at lines 60-83.
- Database URL protocol is checked at lines 87-89.
- Redis URL protocol is checked at lines 90-92.
- Swagger cannot be enabled in production by the implementation at lines
  94-104.

### No confirmed bypass

No environment bypass was confirmed. Production values are not defaulted to
localhost through this validator. An intentionally configured production
database/Redis URL can still be malformed at the host-level beyond protocol
checking, but host policy was not supplied and is not a speculative secret.

Production status: **MEDIUM limitation** only if startup must validate concrete
DNS/host topology. This is not claimed as a current secret-leak vulnerability.

## 5. CORS

### Verified

- The parser rejects wildcard, paths, query, fragments, invalid protocols,
  credentials, and `null` at
  `apps/api/src/config/environment.validation.ts:116-167`.
- Runtime exact matching uses `URL.origin` and `includes`
  `apps/api/src/config/cors.policy.ts:1-16`.
- Main bootstrap uses an exact callback and credentials
  `apps/api/src/main.ts:10-22`.
- Missing Origin is allowed for non-browser clients. This is intentional and
  documented by the implementation behavior.

### No confirmed CORS finding

No substring/suffix matching, wildcard, or origin reflection was found.

## 6. Exception Filter and Error Envelope

### CONFIRMED MEDIUM - F1

**File:** `apps/api/src/common/filters/http-exception.filter.ts`

**Lines:** 37-51

The filter sets:

```ts
const path = request.originalUrl ?? request.url ?? "";
```

`originalUrl` includes query strings. Therefore a query parameter such as
`?token=...`, `?password=...`, or `?email=...` can be copied into both the
public error envelope and the HTTP error log metadata path.

Impact:

- sensitive query values may appear in API response JSON
- sensitive values may appear in logs/tracing
- correlation logs can create a privacy incident

Remediation:

- strip query parameters before setting `path`
- retain route template/path where possible
- reject/log only a bounded allowlisted path

### CONFIRMED MEDIUM - F2

**File:** `apps/api/src/common/filters/http-exception.filter.ts`

**Lines:** 100-109

For a Nest `BAD_REQUEST`, validation arrays are copied directly into
`validationErrors` after a 500-character filter. No allowlist, field-level
redaction, or value removal is guaranteed.

An arbitrary exception implementation or future Auth DTO could place submitted
values or internal field names in the nested message array.

Impact:

- password or secret values may be disclosed if they appear in custom exception
  messages
- DTO internals may assist enumeration or reconnaissance

Remediation:

- validate only fixed field codes or sanitized class-validator messages
- never copy raw values
- cap count/length and strip implementation identifiers

### Outside-HTTP behavior

The filter is an HTTP BaseExceptionFilter and has no known WebSocket/cron
handling path in this implementation. Outside-HTTP exceptions are not handled
by this filter, and no such handlers exist currently.

No confirmed stack/SQL leak was found.

## 7. Correlation IDs and Logging

### Findings

- Strict 64-character pattern: `^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$`.
- Missing/invalid IDs generate UUIDs.
- Header and envelope use the same request value.
- CR/LF and whitespace are rejected.
- Logs include correlation ID, status, code, method, and path.

### LOW - F3

Query-secret leakage can enter logs through `path` in the exception filter.
This is the same underlying exposure as F1.

No direct logging of Authorization headers, cookies, request bodies, or
exception objects was found.

## 8. Liveness and Readiness

### Verified

- Liveness has no Prisma/Redis dependency at
  `apps/api/src/app.service.ts:16-21`.
- Readiness checks PostgreSQL and Redis separately at lines 23-47.
- Readiness uses 3-second timeout Promises.
- `/api/health` retains readiness-compatible behavior.
- `/api/readiness` sets 503 for degraded response.

### LOW - F4

`Promise.race` does not cancel the underlying Prisma or Redis promise:

- `app.service.ts:53-63`

The HTTP method waits at most 3 seconds, but an underlying operation can remain
active after the timeout. For repeated readiness requests, this could create
pending database/Redis work, but no confirmed uncontrolled resource leak was
measured.

Remediation:

- use AbortSignal/cancellable client calls when supported
- close/cancel Redis/Prisma request handles
- enforce a readiness request circuit/lock

No readiness test established a measured in-flight operation count.

## 9. Test Environment Safety

### Verified

- Unit and E2E setup reject `NODE_ENV=production`.
- Database/Redis unknown hosts are rejected by local-host allowlist.
- E2E overrides Prisma and Redis providers before app initialization.
- OpenAPI test also overrides Prisma and Redis.
- No database test operation was found.

### No confirmed bypass

The test setup allows `localhost`, `127.0.0.1`, and `::1`. URL parsing does
not execute a connection.

No test script in the repository was found to set a real provider after the
overrides.

## 10. Swagger and OpenAPI

### Verified

- Swagger is enabled only outside production or with explicit production
  policy in `main.ts`.
- Runtime Swagger includes root, health, liveness, and readiness.
- Checked-in OpenAPI includes the same foundation paths.
- No auth/user/product endpoint is documented.

### LOW - F5

The checked-in OpenAPI defines `ApiErrorEnvelope` as a component, but endpoint
responses do not attach error schemas. Unknown route, validation, 401/403/429,
and 500 responses are not fully represented.

Impact:

- client/generated contract cannot accurately model errors
- future auth work could repeat drift

Remediation:

- attach error response schema to relevant endpoints
- add contract-drift test

## 11. Scope and Change Verification

No package manifest or lockfile changes were found in the scoped baseline
comparison.

The baseline changed:

- implementation files intentionally listed in the Phase 1A baseline
- test files
- contracts/docs
- `.env.example`

No Prisma schema, migration, Docker/Compose, SQL, or package manifest change
was observed.

No authentication or product functionality was added.

Formatting only:

- several existing scaffold module/controller/service TypeScript files were
  normalized by Prettier. No intentional behavior change was identified.

## 12. Test Execution Results

| Check                        | Exit code | Result         | Safety                            |
| ---------------------------- | --------: | -------------- | --------------------------------- |
| `pnpm --filter api build`    |         0 | PASS           | Generated dist/build output only  |
| `pnpm --filter api lint`     |         0 | PASS           | No external service               |
| `pnpm --filter api test`     |         0 | PASS, 24/24    | Mocked/unit setup                 |
| `pnpm --filter api test:e2e` |         0 | PASS, 12/12    | Prisma/Redis providers overridden |
| Docker/Prisma/SQL            |   NOT RUN | Not applicable | Explicitly excluded               |

The unit and E2E setup does not connect to production or development database
endpoints.

## 13. Findings Register

| ID  | Severity  | File                                                   | Lines                                   | Finding                                                                                    | Confidence |
| --- | --------- | ------------------------------------------------------ | --------------------------------------- | ------------------------------------------------------------------------------------------ | ---------- |
| F1  | 🟡 MEDIUM | `apps/api/src/common/filters/http-exception.filter.ts` | 37-51                                   | `originalUrl` copies query parameters into public/logged path                              | 9/10       |
| F2  | 🟡 MEDIUM | `apps/api/src/common/filters/http-exception.filter.ts` | 100-109                                 | Validation message arrays are copied into public response without field/value allowlisting | 8/10       |
| F3  | ⚪ LOW    | `apps/api/src/app.service.ts`                          | 53-63                                   | Readiness timeout does not cancel underlying Prisma/Redis work                             | 7/10       |
| F4  | ⚪ LOW    | `docs/openapi.yaml`                                    | Component at bottom; no error responses | Error envelope component exists but endpoints do not attach error responses                | 9/10       |

No CRITICAL or HIGH security vulnerability was confirmed.

## 14. Unverified Claims and Limitations

- No live PostgreSQL/Redis readiness was tested.
- No production CORS deployment topology was provided.
- No live browser preflight was executed after this audit.
- No real secret/environment file was read.
- No live KMS/email/audit implementation exists to review.
- No Git diff is available, so changed-line attribution is not fully proven.

## 15. Recommended Remediation Priorities

1. Strip query parameters from exception `path`.
2. Enforce validation-errors allowlist and cap count/size.
3. Cancel or isolate underlying readiness operations when timeout occurs.
4. Attach error schemas to OpenAPI endpoint responses.
5. Add tests for query-secret paths and custom validation message values.

## 16. Final Decision

# CONDITIONAL PASS - REMEDIATION REQUIRED

Phase 1A is functionally passing and no confirmed CRITICAL or HIGH
vulnerability was found. Closure should wait until F1 and F2 are remedied
because they directly affect public/logged sensitive data.

F3 and F4 should be resolved before authentication or readiness integration
work expands.

## 17. Final Safety Attestation

- No source code was modified.
- No file was deleted or renamed.
- No dependency or lockfile was changed.
- No database, Prisma, SQL, Docker, Redis, or external service operation was
  performed.
- No real environment file or secret was read or exposed.
- No authentication or product functionality was implemented.
