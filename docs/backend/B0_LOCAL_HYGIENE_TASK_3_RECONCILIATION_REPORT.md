# B0 Local Hygiene — Task 3 Reconciliation Report

**Date:** 2026-12-07  
**Mode:** Controlled, narrowly scoped repository-hygiene remediation  
**Overall result:** **PASS** for lockfile reconciliation; environment-template credentials remain **NOT VERIFIED**

## 1. Lockfile dependency investigation

### Workspace and manifests

- Root `pnpm-workspace.yaml` includes `apps/*` and `packages/*`; therefore `apps/web` is a root workspace package. **PASS**
- Root package manager is `pnpm@9.15.9`; `apps/web/package.json` declares the same package manager. **PASS**
- CI runs `pnpm install --frozen-lockfile` from the repository root and builds the web app with `pnpm --filter web build`. No `working-directory` changes the install to `apps/web`. **PASS**
- Root development documentation instructs installation from the repository root. The web README says the app is in the monorepo, instructs installation of workspace dependencies, and documents `pnpm --dir apps/web` only for app commands. **PASS**
- The web package scripts contain app tasks (`dev`, `build`, `start`, `lint`), not a separate lockfile/install workflow. **PASS**

### Lockfile comparison

| Property | Root `pnpm-lock.yaml` | `apps/web/pnpm-lock.yaml` |
|---|---|---|
| Lockfile format | `9.0` | `9.0` |
| Importer structure | Workspace importers, including `apps/web` | One standalone `.` importer |
| Current web manifest dependency names represented | 20 of 20 | 11 of 20 |
| Overlapping package entries | — | All 11 overlapping specifiers and resolved-version fields match the root importer |

The nested importer omits these nine dependencies present in both the current web manifest and root web importer:

- `@amir-chat/api-client`
- `@amir-chat/design-tokens`
- `@amir-chat/shared-types`
- `@tanstack/react-query`
- `framer-motion`
- `gsap`
- `lenis`
- `livekit-client`
- `lucide-react`

### Operational references and decision

**Decision: Remove the nested lockfile.**

The nested lockfile is demonstrably unused by the repository's operational workflows and documented process:

- No script, workflow, source package, or infrastructure file references `apps/web/pnpm-lock.yaml`.
- The only exact-path references found in documentation are historical audit reports describing the file, not instructions or dependencies that consume it.
- CI and development instructions install at the workspace root.
- The root lockfile's `apps/web` importer matches all 20 current web manifest dependency names. The nested importer is stale relative to that manifest and lacks nine entries.
- No independent web deployment configuration or package-install job depending on the nested lockfile was found in the inspected project files.

The nested lockfile therefore represents a stale standalone lockfile rather than the canonical workspace dependency state. It was removed, and only that nested lockfile was deleted.

## 2. Root lockfile integrity

- Root lockfile existed before and after the nested-file removal. **PASS**
- SHA-256 before removal: `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`
- SHA-256 after removal: `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`
- Root `apps/web` importer remains present. **PASS**
- Root importer contains all 20 current web manifest dependency names. **PASS**
- No root lockfile modification or dependency installation occurred. **PASS**

## 3. Environment template safety

Only `.env.example` was parsed in memory. The parser emitted variable names and classifications only. No value is reproduced here. `.env` and `apps/api/.env` were not opened.

| Variable name | Classification |
|---|---|
| `DATABASE_URL` | **NOT VERIFIED** — contains embedded user-info; both user-info fields lack clear placeholder markers. Do not assume the local/private destination makes the embedded credentials harmless. |
| `JWT_SECRET` | **NOT VERIFIED** — sensitive value was not confidently identifiable as a harmless placeholder. |
| `LIVEKIT_API_KEY` | **NOT VERIFIED** — sensitive value was not confidently identifiable as a harmless placeholder. |
| `LIVEKIT_API_SECRET` | **NOT VERIFIED** — sensitive value was not confidently identifiable as a harmless placeholder. |
| `REDIS_URL` | **PASS** — classified as a local/private service URL; no embedded user-info was reported. Value not disclosed. |
| `LIVEKIT_URL` | **PASS** — classified as a local/private service URL; no embedded user-info was reported. Value not disclosed. |
| `CORS_ORIGINS` | **PASS** — classified as local/private origin configuration; value not disclosed. |

No authentication or network connection was attempted. The template was not modified because the values cannot confidently be classified as harmless placeholders. Minimum safe action: owner privately replace each uncertain credential with an unmistakably nonfunctional placeholder, then rerun the same value-suppressing audit before publication. Do not copy any values into reports or logs.

## 4. Unresolved risks

1. **NOT VERIFIED** — The four credential-bearing template entries above could plausibly be usable credentials; their values were intentionally not disclosed or tested.
2. **NOT VERIFIED** — No frozen-lockfile install was run, so runtime pnpm behavior was not tested.
3. **NOT VERIFIED** — The workspace has no Git metadata; no Git diff/index check could verify a global changed-file list. The actions performed in this task were limited to deleting the nested lockfile and creating this report; the root lockfile hash is unchanged.
4. **PASS** — No repository script/workflow/documented installation process depends on the nested lockfile. Historical audit references are descriptive only.

## 5. Exact files changed

- Deleted: `apps/web/pnpm-lock.yaml`
- Created: `docs/backend/B0_LOCAL_HYGIENE_TASK_3_RECONCILIATION_REPORT.md`
- Modified: none
- Root `pnpm-lock.yaml`: unchanged
- Root/web package manifests and workspace configuration: unchanged
- `.env.example`: unchanged

## 6. Commands and exit codes

| Command/check | Exit/result |
|---|---|
| Read-only views of root/web `package.json`, `pnpm-workspace.yaml`, `.github/workflows/ci.yml`, `turbo.json`, `apps/web/README.md`, and `docs/DEVELOPMENT.md` | Completed; no files modified. |
| `Get-FileHash -LiteralPath 'C:\Users\HP\Desktop\amir\amir-chat\pnpm-lock.yaml' -Algorithm SHA256` before deletion | 0; recorded hash `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA`. |
| Lockfile metadata/importer parser over root and nested lockfiles | 0; both format `9.0`; root web importer present; nested has only `.` importer. |
| Importer dependency/specifier/resolution comparison, emitting package names/counts only | 0; 20 current manifest names present in root importer; 11 overlapping nested entries match; 9 web dependencies are missing from the nested importer. |
| Broad `rg` reference scan over app trees | Timed out at the tool's 20-second limit while traversing dependency links; not used as evidence. |
| Targeted `rg` scan for lockfile path references in workflows, API scripts, web source/README/manifest, packages, and infrastructure | No matches (ripgrep no-match exit 1). |
| Targeted `rg` scans of workflows and relevant development/web documentation for install and web build commands | 0; root install and workspace-filtered/app commands found. |
| `Get-FileHash -LiteralPath 'C:\Users\HP\Desktop\amir\amir-chat\pnpm-lock.yaml' -Algorithm SHA256` after deletion | 0; hash identical to pre-deletion value. |
| `Select-String -LiteralPath 'C:\Users\HP\Desktop\amir\amir-chat\pnpm-lock.yaml' -Pattern '^  apps/web:\s*$'` plus nested-file existence check | 0; root importer present, nested lockfile absent. |
| In-memory PowerShell classifier reading only `.env.example`, outputting sensitive variable names/status and database user-info booleans | 0; uncertain values classified **NOT VERIFIED**; no values emitted. |

No Git initialization/mutation, GitHub access, dependency installation/update, Docker, CI, database operation, migration, seed, integration test, or authentication attempt was performed.

## 7. Final readiness assessment

- Nested web lockfile reconciliation: **PASS**
- Root canonical lockfile integrity: **PASS**
- Web package workspace membership: **PASS**
- Environment template credential safety: **NOT VERIFIED**
- Overall repository preparation readiness: **BLOCKED** pending owner review and replacement/confirmation of the uncertain template credentials.

Stop here pending owner review. No CI execution or repository publication was performed.

