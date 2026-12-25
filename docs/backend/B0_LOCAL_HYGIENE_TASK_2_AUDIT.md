# B0 Local Hygiene — Task 2 Audit

**Date:** 2026-12-07  
**Mode:** Read-only environment-template and lockfile audit  
**Result:** **PASS** for workspace membership and template placeholder indicators; **NOT VERIFIED** for independent lockfile intent and full credential safety.

## 1. Environment template findings

Only the root `.env.example` was read. The `.env` and `apps/api/.env` files were not opened. The classifier emitted variable names and classifications only; no environment values were printed or recorded.

| Variable name | Classification |
|---|---|
| `NODE_ENV` | Non-secret runtime configuration by name. |
| `API_PORT` | Non-secret port configuration by name. |
| `WEB_PORT` | Non-secret port configuration by name. |
| `ADMIN_PORT` | Non-secret port configuration by name. |
| `CORS_ORIGINS` | Local/private origin configuration; no origin value disclosed. |
| `SWAGGER_ENABLED` | Non-secret feature/configuration flag by name. |
| `DATABASE_URL` | Local/private database URL with embedded user-info; treat as potentially sensitive until the owner confirms the embedded authentication is disposable placeholder data. |
| `REDIS_URL` | Local/private service URL; no value disclosed. |
| `JWT_SECRET` | Sensitive variable; value appeared placeholder-like under marker-based classification. |
| `LIVEKIT_URL` | Local/private service URL; no value disclosed. |
| `LIVEKIT_API_KEY` | Sensitive variable; value appeared placeholder-like under marker-based classification. |
| `LIVEKIT_API_SECRET` | Sensitive variable; value appeared placeholder-like under marker-based classification. |

### Placeholder and sensitivity assessment

- **PASS** — `JWT_SECRET`, `LIVEKIT_API_KEY`, and `LIVEKIT_API_SECRET` values matched explicit placeholder-style markers in the private in-memory classification. No values are reproduced here.
- **NOT VERIFIED** — `DATABASE_URL` includes user-info. Although classified as a local/private service URL, its embedded authentication must not be assumed safe from that fact alone.
- **NOT VERIFIED** — This inspection does not prove that placeholder-looking values cannot authenticate anywhere. Owner should confirm locally that template values are disposable and are not valid credentials.
- **PASS** — No actual template value was emitted in the command output or included in this report.

## 2. Workspace configuration

The root `package.json` identifies the workspace as `amir-chat` and pins `pnpm@9.15.9`. Its `pnpm-workspace.yaml` includes:

- `apps/*`
- `packages/*`

The web app is at `apps/web`, so it is included in the root pnpm workspace.

The web package manifest identifies itself as `web` and also declares `pnpm@9.15.9`. This is consistent with the root package manager declaration. A package-manager declaration in the app manifest is not by itself evidence that it is independently managed.

**Workspace membership: PASS.**

## 3. Lockfile comparison

| Property | Root `pnpm-lock.yaml` | `apps/web/pnpm-lock.yaml` | Assessment |
|---|---|---|---|
| Lockfile format | `9.0` | `9.0` | **PASS** — format versions match. |
| Importers | Root, admin, API, web, and workspace package importers (including empty package importers) | One root importer (`.`) | **NOT VERIFIED** — the structures differ as expected for workspace versus standalone lockfiles. |
| Web importer | `apps/web` importer present | Standalone `.` importer | Definitions differ. |
| Direct web dependencies | Matches the current web manifest dependency names | Missing nine current web dependencies: `@amir-chat/api-client`, `@amir-chat/design-tokens`, `@amir-chat/shared-types`, `@tanstack/react-query`, `framer-motion`, `gsap`, `lenis`, `livekit-client`, and `lucide-react` | **FAIL** — nested importer is inconsistent with the current web manifest. |
| Shared importer entries | — | — | **PASS** — for the 11 overlapping package entries, specifier and resolved-version fields match. |

The root lockfile contains the current web workspace importer and its dependency names. The nested lockfile has only a standalone importer and omits the nine dependencies listed above. The nested file is therefore inconsistent with the current web manifest as inspected. A frozen-lockfile install from the nested file may fail or may represent an older standalone state; no install was run to test behavior.

The nested lockfile’s presence is evidence of a separate lockfile artifact, but **NOT VERIFIED** evidence that the web app is intentionally independently package-managed. The workspace glob, root importer, and matching package-manager declarations instead support use of the root workspace lockfile.

## 4. Risks and recommended actions

1. **NOT VERIFIED** — Owner should confirm privately that embedded `DATABASE_URL` user-info in `.env.example` is disposable placeholder data. If it is valid outside a local disposable environment, replace it with a non-credential placeholder before any repository publication.
2. **NOT VERIFIED** — Owner should confirm all secret-looking template values are nonfunctional placeholders; the report intentionally does not include their values.
3. **FAIL** — Owner should decide whether `apps/web/pnpm-lock.yaml` is obsolete or intentionally maintained. Do not remove or rewrite it without explicit approval. If kept, align its importer with the current manifest; if not, remove only with separate approval.
4. **PASS** — Use the root workspace lockfile for workspace installation; `apps/web` is covered by `apps/*`.
5. **NOT VERIFIED** — No frozen-lockfile install was run, so neither lockfile’s operational behavior was tested.

## 5. Commands and exit codes

All commands were read-only and operated only on the requested template, manifests, workspace file, and lockfiles.

| Command/check | Exit code | Result |
|---|---:|---|
| PowerShell parser reading only `.env.example`, classifying each assignment in memory, and emitting variable names/classifications only | 0 | 12 variables classified; no values emitted. |
| PowerShell `Get-Content -Raw` + `ConvertFrom-Json` for root and web package manifests; `Get-Content` of `pnpm-workspace.yaml`, emitting package identity, package manager, and workspace globs only | 0 | Root/web package manager and workspace membership confirmed. |
| PowerShell metadata parser reading root and nested lockfiles, emitting `lockfileVersion` and importer keys only | 0 | Both use format `9.0`; root has workspace importers; nested has one `.` importer. |
| PowerShell normalized importer comparison using in-memory SHA-256 and line counts | 0 | Web importer bodies differ; hashes and dependency values were not included in this report. |
| PowerShell importer dependency comparison, emitting package names only | 0 | Nine packages exist in root web importer but are absent from nested importer. |
| PowerShell comparison of shared importer specifier/resolution fields, emitting counts and differing package names only | 0 | 11 entries overlap; no shared specifier or resolution differences. |

No `.env` or `apps/api/.env` content was read. No Git, GitHub, dependency install/update, Docker, database, or source-code operation was performed.

## 6. Files modified

- **Existing files modified:** None.
- **New file created:** `docs/backend/B0_LOCAL_HYGIENE_TASK_2_AUDIT.md` — this report.

**Final status: PASS** — requested read-only inspection and reporting completed. Lockfile intent and credential-placeholder safety remain **NOT VERIFIED** pending owner review. Stop here pending explicit owner approval.

