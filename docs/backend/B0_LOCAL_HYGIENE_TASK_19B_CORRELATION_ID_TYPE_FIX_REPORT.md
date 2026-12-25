# AMIR CHAT — Task 19B Correlation ID Request Type Fix

**Task date:** 2026-12-08  
**Scope:** Correct the correlation-ID helper input type and its two test stubs.

## Result

**FINAL STATUS: PASS**

The two TS2352 errors are fixed without weakening type safety. The focused spec, API TypeScript check, Oxlint, and Prettier all pass. Existing test inputs, assertions, correlation-ID behavior, and Express middleware integration are preserved.

## Files changed

1. `apps/api/src/common/middleware/correlation-id.middleware.ts`
2. `apps/api/src/common/middleware/correlation-id.middleware.spec.ts`
3. `docs/backend/B0_LOCAL_HYGIENE_TASK_19B_CORRELATION_ID_TYPE_FIX_REPORT.md` — this report

No other source, test, configuration, package, lock, or environment file was changed.

## Correction

Before:

```ts
export function getCorrelationId(request: Request): string
```

After:

```ts
export function getCorrelationId(request: Pick<Request, 'headers'>): string
```

`getCorrelationId` reads only `request.headers`, so its parameter now describes its actual structural dependency. The middleware still accepts a complete Express `Request`, which is assignable to `Pick<Request, 'headers'>`.

The two test stubs retain their original `headers` values and assertions, but no longer assert that partial objects are complete Express `Request` instances. The now-unused `Request` type import was removed from the spec. No `unknown` cast or assertion bypass was introduced.

## Validation

All commands ran from `apps/api`. Test execution used the existing service-free test guard with `NODE_ENV=test`; the four database/Redis URL variables checked by the guard were removed from the temporary PowerShell process without reading their values.

| Check | Exact command | Exit | Result |
|---|---|---:|---|
| Focused spec | `pnpm test -- 'src\\common\\middleware\\correlation-id.middleware.spec.ts'` | 0 | 1 test file passed; 4 tests passed |
| API TypeScript | `pnpm exec tsc --noEmit --incremental false --pretty false` | 0 | No diagnostics; the two TS2352 errors are gone |
| Oxlint | `pnpm exec oxlint --type-aware 'src\\common\\middleware\\correlation-id.middleware.ts' 'src\\common\\middleware\\correlation-id.middleware.spec.ts'` | 0 | No diagnostics |
| Prettier | `pnpm exec prettier --check '.\src\common\middleware\correlation-id.middleware.ts' '.\src\common\middleware\correlation-id.middleware.spec.ts'` | 0 | Both files use Prettier code style |

### Formatting iteration

The first Prettier check after the type edit returned exit `1`, identifying only the helper signature’s multiline layout. That signature was adjusted manually to the formatter’s single-line layout; Prettier was never run in write mode. The test, TypeScript, Oxlint, and Prettier checks were then all rerun, with the final results above.

## Behavior and blockers

- Both supplied and invalid-header test inputs are unchanged.
- Test expectations are unchanged.
- `correlationIdMiddleware` continues to accept Express `Request` and calls the helper with that real request type.
- No unrelated TypeScript diagnostics appeared in the API check.
- No unrelated blockers were discovered within the authorized validation scope.
- No fixes beyond the two authorized source-file changes were implemented.

No broad test suite, build, Docker, database, migration, seed, CI, Git, or network operation was run.
