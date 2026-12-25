# B0 Local Hygiene Task 5 — Test Fixtures & Repository Privacy Audit

**Audit date:** 2026-12-07  
**Project root:** `C:\Users\HP\Desktop\amir\amir-chat`  
**Mode:** Read-only audit; this report is the only file created.

## Executive summary

**Readiness decision: NOT READY — owner review required before a first commit or distribution.**

No confirmed live credential, private-key file, database dump, or realistic user-record export was identified in the inspected text and file metadata. The sanitized `.env.example` contains unmistakably nonfunctional placeholders for the four credential-bearing variables checked. Several items remain unverified: 36 documentation screenshots were not visually/OCR-inspected; a non-placeholder email-like value appears in a web component; a test-only database URL contains user-info that is not clearly placeholder text; and local infrastructure identifiers occur in historical reports.

These are conservative review findings, not claims that actual private data or usable credentials were confirmed. No values, addresses, identifiers, or secrets are reproduced here. No actual environment file was opened, and no tracking status is asserted because the project root has no `.git` metadata.

This audit does not close Backend Phase 1B / B0. PostgreSQL integration, migrations, privilege verification, cleanup evidence, and CI execution remain separate acceptance requirements.

## 1. Scope and exclusions

The audit inventoried files under the project root, excluding dependency, build, and cache directories:

`node_modules`, `.next`, `dist`, `build`, `.dart_tool`, `.gradle`, `.turbo`, `.cache`, `cache`, `coverage`, `target`, `Pods`, `DerivedData`, `.expo`, `.vercel`, and `.git`.

Actual `.env` files, including `.env` and `apps/api/.env`, were excluded without opening or reading their contents. Other `.env.*` files were excluded from content scanning. Only the root `.env.example` was deliberately inspected, in memory, with value-suppressing checks; any nested environment templates were not inspected.

The inspection covered source and tests, documentation and reports, supported text configuration/data formats, migration/seed-related filenames, upload-related paths, static asset filenames and sizes, and relevant ignore files. No tests, application code, migrations, seeds, or scripts were executed.

## 2. Inventory summary

**PASS —** 392 eligible files were inventoried before this report was created. The broad in-memory text-pattern scan covered 255 eligible text files; the identity-field pass covered 237. No eligible text file exceeded the 2 MB scan limit.

Relevant file counts:

| Category | Count |
|---|---:|
| Markdown | 59 |
| JSON | 19 |
| SQL | 1 |
| YAML / YML | 7 / 1 |
| XML | 12 |
| Text | 8 |
| CSV / TSV | 0 / 0 |
| Log / snapshot | 0 / 0 |
| PDF / office documents | 0 |
| Archives | 0 |

The single SQL file is a Prisma migration; no SQL `INSERT INTO` statements were found. No dedicated `fixture` or `seed` directories were found. Twenty-five test/spec-related paths were identified by filename/path heuristics. One identity-shaped test field in `apps/api/test/app.e2e-spec.ts:93` was classified as **SAFE TEST DATA**; its value is not reproduced.

There are 36 PNG documentation screenshots under `docs/phase-2.4.1/screenshots/`, 28 mobile-app image assets, and 10 SVG assets. No individual eligible file exceeded 1 MB. The `apps/api/src/uploads/` paths contain upload-related source files; no uploaded sample documents or images were identified.

No recognized database, backup, archive, credential-file, or private-key/certificate filename suffixes were found in the eligible inventory, including common PEM, key, certificate, keystore, SQLite, dump, and backup formats. No PEM private-key or certificate block was detected in scanned text.

## 3. Inspection methods and limitations

- Recursive file inventory used metadata only and skipped the directories listed above. Actual environment files were excluded before file content was read.
- Text classification ran in memory and reported only relative path, line number, pattern category, and classification. Matched values were not printed or copied into this report.
- Checks covered email and phone-field patterns, address-shaped text, secret-like assignments, bearer/JWT-shaped tokens, database/Redis URLs, private-key markers, identity-shaped fields, URL hosts, private/loopback IP literals, and UUID/long-hex-shaped identifiers.
- The `.env.example` check confirmed each of `DATABASE_URL`, `JWT_SECRET`, `LIVEKIT_API_KEY`, and `LIVEKIT_API_SECRET` occurs once and is classified as a nonfunctional placeholder. No values are included.
- Root and nested `.gitignore` files were read. Repository presence was checked using filesystem metadata only; no Git command was run.
- Binary image pixels were not opened, OCR-scanned, or otherwise inspected. Screenshot contents and any names, account details, balances, or other visible data therefore remain **NOT VERIFIED**. Mobile icons and other binary image assets were also not visually inspected.
- Pattern scans cannot reliably determine whether an arbitrary name, identifier, or address is real, nor can they prove the absence of all sensitive data. URL ownership and production status were not externally verified; no network requests were made.
- A first URL-classifier attempt exited with an invalid-URL parsing error. It printed no matched values and made no changes. The corrected value-suppressing scan completed successfully.

## 4. Findings grouped by severity

### CRITICAL

**None identified.**

### HIGH

**None identified.**

### MEDIUM

#### F-1 — Documentation screenshots have unverified visible content

- **Path:** `docs/phase-2.4.1/screenshots/{ar,en}/{compact,standard}/` (36 PNG files)
- **Category:** Potential personal, account, or production-derived information in images
- **Classification:** **NOT VERIFIED**; potential exposure, not confirmed
- **Ignore status:** No matching root exclusion was found. Actual tracked/untracked status is **NOT VERIFIED**.
- **Assessment:** Filenames identify application screens, including profile and wallet views. Image pixels were deliberately not inspected, so synthetic versus real names, balances, or account details cannot be established.
- **Recommended handling:** Owner should visually review each screenshot before distribution; redact or replace any non-synthetic or private content.
- **Separate owner authorization required:** Yes. This audit made no image changes.

### LOW

#### F-2 — Non-placeholder email-like value in web component

- **Path:** `apps/web/src/components/velora-experience.tsx:1100`
- **Category:** Contact information / possible personal identifier
- **Classification:** **SUSPECTED**; public business contact versus personal or private value is not verified
- **Ignore status:** No matching root exclusion was found. Actual tracked/untracked status is **NOT VERIFIED**.
- **Assessment:** A non-placeholder email-shaped value is present. Its value is suppressed; this report does not establish that it is personal or private.
- **Recommended handling:** Owner should confirm it is authorized public contact information or replace it with reserved example data if it is not intended for distribution.
- **Separate owner authorization required:** Yes.

#### F-3 — Test-only database URL contains user-info not clearly identifiable as a placeholder

- **Path:** `apps/api/src/config/environment.validation.spec.ts:84`
- **Category:** Database connection string / credential-like test input
- **Classification:** **NOT VERIFIED**
- **Ignore status:** No matching root exclusion was found. Actual tracked/untracked status is **NOT VERIFIED**.
- **Assessment:** The URL occurs in a test/spec file and uses a loopback host, but the user-info components did not match the explicit placeholder indicators used by the value-suppressing classifier. No connection or authentication was attempted.
- **Recommended handling:** Owner should confirm the components are disposable test-only values; replace with unmistakable placeholders if that cannot be confirmed.
- **Separate owner authorization required:** Yes.

#### F-4 — Private or loopback IP literals in documentation

- **Paths and lines:** `README.md:156, 159, 252`; `docs/DEVELOPMENT.md:97`; `docs/backend/BACKEND_PHASE_1A_SECURITY_AUDIT_REPORT.md:244`; `docs/backend/BACKEND_PHASE_1B_B0_PROTECTED_RESOURCE_VERIFICATION.md:110`; `docs/backend/BACKEND_PHASE_1B_IMPLEMENTATION_PLAN.md:73`
- **Category:** Local/private network infrastructure details
- **Classification:** **SUSPECTED**; values are consistent with local/private development addresses, not confirmed production infrastructure
- **Ignore status:** These are documentation paths and are not excluded by the root rules inspected. Actual tracked/untracked status is **NOT VERIFIED**.
- **Recommended handling:** Owner should confirm these are safe public examples; replace environment-specific addresses with documentation-safe placeholders if they reveal local topology.
- **Separate owner authorization required:** Yes.

#### F-5 — UUID-shaped identifiers in historical B0 reports

- **Paths and lines:** `docs/backend/BACKEND_PHASE_1B_B0_CLOSURE_REPORT.md:25`; `docs/backend/BACKEND_PHASE_1B_B0_IMPLEMENTATION_REPORT.md:360, 546`; `docs/backend/BACKEND_PHASE_1B_B0_PROTECTED_RESOURCE_VERIFICATION.md:107`
- **Category:** Runtime/resource or session-like identifiers
- **Classification:** **NOT VERIFIED**; no evidence these identify users, and values are suppressed
- **Ignore status:** These Markdown reports are not excluded by the root rules inspected. Actual tracked/untracked status is **NOT VERIFIED**.
- **Recommended handling:** Owner should confirm the identifiers are safe to publish; redact if they identify a session, runtime resource, or non-public environment.
- **Separate owner authorization required:** Yes.

## 5. Safe test data and other observations

- **SAFE TEST DATA:** Reserved example-domain email samples occur in `docs/PHASE_2_2_AUTH_POLICY_FINALIZATION.md` at lines 190, 196–197, and 494–496. Their values are not reproduced.
- **SAFE TEST DATA:** The sanitized root `.env.example` passed value-suppressed placeholder checks for all four targeted variables. The root ignore rules exclude `.env` and `.env.*` while explicitly allowing `.env.example`.
- Database/Redis URL patterns elsewhere in test/configuration files were confined to loopback or single-label service aliases, or were placeholder/test-like inputs. No network access was used. Finding F-3 remains separately flagged because its user-info did not have an explicit placeholder indicator.
- Public documentation/schema URLs, local development endpoints, and external asset references appeared in source and docs. URL ownership was not externally verified; no authenticated or network access occurred.
- Long hexadecimal strings in source-baseline and report files were consistent with integrity/checksum metadata. Their values are omitted; no credential classification was made for those hashes.
- No confirmed bearer token, JWT, actual password, live API credential, private key, or realistic user/account export was identified in the inspected text scope. This is not a guarantee about excluded files or uninspected image pixels.

## 6. Ignore-rule observations

**PASS —** The root `.gitignore` covers dependency/build/cache paths, logs, OS artifacts, environment files with the `.env.example` exception, and `*.tsbuildinfo`. Relevant nested rules also cover mobile build output and IDE files; the Android ignore file covers Android keystore/JKS material and local key properties. The web/admin ignore files include PEM and environment patterns.

**NOT VERIFIED —** Since `.git` metadata is absent, whether any file is tracked or untracked cannot be determined. No tracking claim is made.

**Recommendations only; no ignore rules were changed:**

- Consider root-level exclusions for private key/certificate formats and local database/dump/backup files, including common `.pem`, `.key`, `.crt`, `.cer`, `.der`, `.p12`, `.pfx`, `.jks`, `.keystore`, `.db`, `.sqlite`, dump, and backup variants. Some mobile-specific key formats are already covered by nested rules.
- Consider a narrowly scoped local-upload/private-test-data exclusion if such artifacts are introduced. No upload samples or local database files were identified in this audit.
- Do not automatically ignore all documentation screenshots as a substitute for review; first establish that their visible content is synthetic and approved for distribution.

## 7. Files not inspected

- Actual `.env` and `apps/api/.env` files, and other `.env.*` files: intentionally excluded by the safety requirements; contents and, for this audit, their existence are **NOT VERIFIED**.
- Dependency/build/cache directories listed in Scope: excluded as generated/dependency content.
- Screenshot and other image pixels: not opened or OCR-scanned; visual content is **NOT VERIFIED**.
- Database contents, Docker resources, protected resources, and external services: not accessed.

## 8. Status summary

| Area | Status | Result |
|---|---|---|
| Workspace inventory | PASS | 392 eligible files inventoried; generated/dependency directories excluded |
| Text pattern scan | PASS | No confirmed live secret or personal record found; findings remain unverified as noted |
| `.env.example` placeholder classification | PASS | Four target variable names occur once and pass nonfunctional-placeholder checks |
| Actual environment files | NOT VERIFIED | Intentionally not opened or inspected |
| Screenshot privacy | NOT VERIFIED | 36 images require owner visual review |
| `.gitignore` baseline assessment | PASS | Core env, dependency, generated, log, and platform-specific rules are present |
| File tracking state | NOT VERIFIED | No `.git` metadata is present |
| Git/Docker/database/network/test execution | NOT APPLICABLE | None was run or accessed |
| Repository privacy readiness | FAIL | Owner review is required for F-1 through F-5 before distribution |

## 9. Commands/checks and exit codes

All commands were read-only. Inline scanners emitted only metadata and classifications, never matched values.

| Check | Exit code | Result |
|---|---:|---|
| PowerShell recursive file inventory with generated/dependency and environment-file exclusions | 0 | Completed |
| Python in-memory text-pattern and fixture classification | 0 | Completed |
| Value-suppressed `.env.example` classification | 0 | Completed |
| PowerShell ignore-file, file-metadata, and `.git`-presence checks | 0 | Completed |
| Initial URL classifier attempt | 1 | Parser rejected a malformed URL; no file changes or values emitted |
| Corrected value-suppressed URL/IP/identifier classifier | 0 | Completed |
| `rg` metadata-output search to confirm safe line locations | 0 | Completed |
| Git mutations, GitHub access, Docker, databases, migrations, seeds, application execution, tests, and network requests | NOT RUN | Prohibited or outside audit scope |

## 10. Modification confirmation

No existing project file was modified, deleted, moved, renamed, or formatted. No Git state, Docker resource, database, or protected resource was changed or accessed. The only file created for this task is:

`docs/backend/B0_LOCAL_HYGIENE_TASK_5_PRIVACY_AUDIT_REPORT.md`

**Stop condition:** Audit complete. No remediation was performed. Owner review and separate authorization are required before any changes.
