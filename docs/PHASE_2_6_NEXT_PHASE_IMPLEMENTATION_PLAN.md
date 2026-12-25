# AMIR CHAT — Phase 2.6 Next Phase Implementation Plan

**Status:** Planning only. This document does not authorize implementation.

## 1. Executive Summary

**VERIFIED:** `docs/PHASE_2_5_PROJECT_STATUS_AUDIT_REPORT.md` exists and
recommends exactly one immediate next phase:
`Phase 2.4.1 - Final Visual QA Close-out`.

**VERIFIED:** The audit found 36 PNG screenshots with 320x700 or 390x844
dimensions, but no `phase-2.4.1/PHASE_2_4_1_VISUAL_QA_REPORT.md`, and the
latest Flutter widget-test result after the RTL expectation correction is
not verified.

**PROPOSED:** Treat the next implementation phase as a bounded Flutter UI
visual-QA close-out. It should verify and close the nine existing local-preview
screens, rerun safe mobile checks, repair only reproduced UI defects, and
produce evidence.

**BLOCKED:** The required owner approvals for Phase 2.4.1 were not granted by
the Phase 2.5 audit. Authentication, database, backend, payments, wallet
transactions, LiveKit, Socket.IO, and other product phases remain out of scope.

## 2. Phase 2.5 Audit Findings Used

**VERIFIED:** The Phase 2.5 report classified the project as a Flutter mobile
UI prototype plus incomplete Phase 2.4.1 QA. It also found:

- Nine Flutter screen experiences across five tabs and four auxiliary routes.
- Demonstration data is local; no API-backed social, voice, wallet, gift,
  profile, or account behavior exists.
- Auth and 15 structural product modules are not implemented.
- PostgreSQL, Redis, Web, Admin, Prisma, and Docker are foundations only.
- 36 screenshots exist; 18 are 320x700 and 18 are 390x844.
- The visual-language, locale-content, and final-source correspondence of the
  screenshots is not verified.
- The widget suite had one stale navigation-label failure, and the assertion
  correction was not rerun.
- No Git repository metadata exists, so file hashes must replace Git diff
  provenance for the approved close-out.

**REPORTED BUT NOT INDEPENDENTLY RE-RUN:** Historical format, analyze, and
test results in Phase 2.4 reports are evidence of prior work, not current
acceptance.

## 3. Verified Current State

### 3.1 Mobile application

**VERIFIED:** `apps/mobile` is a Flutter application using Riverpod,
GoRouter, Material 3, and the existing locale/theme structure.

**VERIFIED:** The current router defines:

- `/home`
- `/discover`
- `/rooms`
- `/moments`
- `/profile`
- `/room/:roomId`
- `/wallet`
- `/gifts`
- `/settings`

**VERIFIED:** Nine relevant UI experiences exist:

1. Home
2. Discover
3. Voice Rooms
4. Voice Room detail/preview
5. Moments
6. Profile
7. Wallet preview
8. Gift Gallery
9. Settings

**VERIFIED:** The application content is local preview data. Room, voice-seat,
wallet, gift, profile, moment, and follow states are not server-backed.
Voice preview and unavailable actions explicitly describe the preview boundary.

### 3.2 Tests

**VERIFIED:** `apps/mobile/test/widget_test.dart` contains eight widget tests
covering navigation, room filtering/search/preview, discover/moment behavior,
locale direction, wallet/gift unavailable feedback, and compact layouts.

**VERIFIED:** The latest observed post-edit widget-suite pass is not available;
the audit classifies it as NOT VERIFIED.

### 3.3 Evidence files

**VERIFIED:** There are 36 PNG files under
`docs/phase-2.4.1/screenshots/`, grouped into:

- `ar/compact`
- `ar/standard`
- `en/compact`
- `en/standard`

**VERIFIED:** Each group contains nine PNG files. Pixel dimensions match
320x700 or 390x844 by folder, but this is not content or locale verification.

**VERIFIED:** No `docs/phase-2.4.1/PHASE_2_4_1_VISUAL_QA_REPORT.md` exists.

### 3.4 Prerequisite dependencies

**VERIFIED:** Authentication is absent and blocked by outstanding Phase 2.3
decisions and technical review.

**VERIFIED:** Backend, Web, Admin, Prisma, database, Docker, and identity
implementation are outside the current close-out.

**ASSUMPTION:** A local browser can be used for the existing Flutter Chrome
preview, as it was detected in prior environment checks. Final native
Android/iOS verification remains unavailable unless the owner provides a
device/emulator environment.

## 4. Selected Next Phase and Justification

### A. Phase Definition

- **PROPOSED phase:** `Phase 2.4.1 - Final Visual QA Close-out`
- **Objective:** Close evidence gaps for the existing nine Flutter local-preview
  experiences.
- **Business value:** Prevents a prototype UI from being treated as complete
  product implementation and identifies actual responsive/localization defects.
- **Scope:** Source review, visual QA, reproduced UI defect fixes, Flutter
  format/analyze/widget test rerun, and a QA evidence report.
- **Explicit exclusions:** Authentication, database, email, MFA, roles,
  sessions, API product workflows, social persistence, voice integration,
  wallet/transaction behavior, gifts, payments, Web, Admin, and native release
  builds.

**RECOMMENDATION:** This is the smallest bounded next phase because it is
already incomplete and does not depend on any unresolved identity gate.

## 5. Prerequisites and Blockers

**BLOCKED:** Implementation cannot start without explicit approval to:

1. Resume Phase 2.4.1.
2. Edit Flutter source or tests if a reproduced UI defect requires a fix.
3. Create or replace screenshot/report evidence.
4. Permit Flutter cache/build state or generated artifacts as part of QA.

**VERIFIED prerequisite:** The nine screens and test files exist.

**VERIFIED prerequisite:** The Phase 2.5 audit identifies no missing Flutter
dependency or toolchain prerequisite for Chrome/static widget testing.

**PROPOSED smallest prerequisite task:** Obtain the four approvals above,
including permission to overwrite or replace only screenshots for screens
actually inspected and changed.

**BLOCKED:** No visual review or test rerun can establish closure until the
phase is explicitly authorized.

## 6. Scope and Exclusions

### In scope

- Existing Flutter Material 3 UI
- Existing GoRouter navigation
- Existing English/Arabic locale switching
- RTL/LTR behavior
- 320x700 compact and 390x844 standard viewports
- Nine existing local-preview screens
- Existing widget test suite
- Flutter formatting, static analysis, and widget tests
- QA report and screenshot evidence

### Explicit exclusions

- API implementation
- Prisma/schema/migration
- SQL/database connections
- Docker resource changes
- Authentication/authorization/MFA
- Email provider
- Redis fail-closed implementation
- Wallet/ledger/payment implementation
- Gift sending or deduction
- LiveKit/Socket.IO implementation
- Web/Admin modifications
- Native Android/iOS release signing or store submission
- New dependencies or package manifest changes

## 7. Detailed Ordered Task Breakdown

The task IDs below become active only after explicit approval.

| Task ID | Objective                         | Exact files/modules expected to change                                                                                        | Dependencies                                 | Expected outcome                                    | Verification                                 | Acceptance                                                        |
| ------- | --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------- | --------------------------------------------------- | -------------------------------------------- | ----------------------------------------------------------------- | ------------------------------------- | -------------------------------------------------- |
| T1      | Establish before/after provenance | Hash inventory for `apps/mobile/lib`, `apps/mobile/test`, and `docs/phase-2.4.1`                                              | Owner approval; no Git diff assumed          | Restricted file-hash baseline and change inventory  | Recompute SHA-256 hashes                     | Baseline captures existing source/tests/screenshots               |
| T2      | Re-run formatting check           | `apps/mobile` Dart files only if formatting changes are needed                                                                | Existing toolchain; Flutter cache permission | Formatting status recorded                          | `dart format --set-exit-if-changed lib test` | Exit 0 and 0 unintended changes                                   |
| T3      | Re-run static analysis            | `apps/mobile` source/test                                                                                                     | Existing dependencies; no pub update         | Current analyzer issues recorded                    | `flutter analyze --no-pub`                   | Exit 0 or every finding documented and scoped                     |
| T4      | Re-run widget suite               | `apps/mobile/test/widget_test.dart`                                                                                           | Existing test framework                      | Actual final test result                            | `flutter test --no-pub`                      | Exit 0 and all tests pass on final source                         |
| T5      | Verify locale and navigation      | `main.dart`, `app_locale_controller.dart`, `app_strings.dart`, `app_router.dart`, `app_shell.dart` only if reproduced defects | Approved Chrome preview                      | English/LTR and Arabic/RTL behave consistently      | Manual Chrome and widget checks              | Locale text and direction match the selected locale               |
| T6      | Verify compact layout             | Nine page and shared-widget files as needed                                                                                   | T5; 320x700 viewport                         | No overflow or clipped critical controls            | Chrome/widget/interaction review             | No critical/high overflow in all nine screens                     |
| T7      | Verify standard layout            | Nine page and shared-widget files as needed                                                                                   | T5; 390x844 viewport                         | Standard responsive rendering verified              | Chrome/widget/interaction review             | No critical/high overflow or unreadable primary controls          |
| T8      | Verify preview boundaries         | Home, rooms, room detail, moments, profile, wallet, gifts, settings                                                           | T5-T7                                        | Honest unavailable/preview feedback remains visible | Manual and widget assertions                 | No screen claims real voice, gift, payment, account, or API state |
| T9      | Fix only reproduced UI defects    | Only exact Flutter files identified by T5-T8                                                                                  | Owner approval for source edits              | Narrow UI fix                                       | Format/analyze/widget rerun                  | Defect fixed without feature expansion                            |
| T10     | Refresh visual evidence           | `docs/phase-2.4.1/screenshots/ar                                                                                              | en/{compact                                  | standard}/`                                         | Approval to replace screenshots              | 36 or fewer explicitly scoped final images                        | File dimensions and visual inspection | Contents match locale, viewport, source, and route |
| T11     | Produce QA report                 | `docs/phase-2.4.1/PHASE_2_4_1_VISUAL_QA_REPORT.md`                                                                            | T2-T10                                       | Defect/evidence/status document                     | Review report against observed results       | Every screen/locale/viewport has PASS, FAIL, or NOT VERIFIED      |
| T12     | Final close-out review            | QA report and changed-file inventory                                                                                          | T11                                          | Phase 2.4.1 close-out decision                      | Independent report/status review             | No unresolved critical/high defect and all outcomes disclosed     |

### Required ordering

`T1 -> T2 -> T3 -> T4 -> T5 -> T6/T7 -> T8 -> T9 -> T10 -> T11 -> T12`.

T6 and T7 may be executed in one local review session but must be reported
separately. T9 must stop if a fix requires an API, auth, database, or
dependency change.

## 8. Architecture and Data Flow

**VERIFIED:** The Flutter app is independent of TypeScript workspace packages.
Riverpod holds locale and local UI state. GoRouter owns navigation. Pages use
the local demo repository/data and page-local state.

**PROPOSED:** Phase 2.4.1 must preserve this architecture:

`ProviderScope -> AmirChatApp -> GoRouter -> AppShell/Page -> local demo data`.

Responsibilities remain:

- `main.dart`: app locale/theme/router composition
- `app_locale_controller.dart`: local locale state
- `app_strings.dart`: English/Arabic UI strings
- `app_router.dart`: routes and tabs
- `app_theme.dart` / `design_tokens.dart`: visual consistency
- feature pages: local interactions and preview boundaries
- `widget_test.dart`: navigation, localization, layout, and local behavior

No API call, backend flow, auth state, session, or external service is added.

**PROPOSED failure handling:** A visual defect is not converted into a backend
fallback or fake operational feature. It is fixed only if it is a presentation
or localization problem reproducible in the existing source.

## 9. Database Impact Assessment

**VERIFIED:** No database change is required for Phase 2.4.1.

- Prisma schema changes: **No**
- New migration: **No**
- Data migration: **No**
- New indexes/constraints: **No**
- Backup/recovery: **No**
- SQL/database connection: **No**

The current PostgreSQL/Redis containers and test environment must remain
untouched and outside the QA workflow.

## 10. Security Review

**VERIFIED:** This phase is UI-only and should not expose or create secrets.

Requirements:

- Do not present demo balances, profiles, room users, or gift values as real
  account data.
- Keep voice join, wallet, and gift actions in their current unavailable/preview
  states.
- Do not add authentication UI as a fake login feature.
- Do not capture or include environment variables, credentials, tokens, or
  secret-bearing terminal output in screenshots or reports.
- Do not add telemetry that records person data or screenshot content.
- Preserve preview-only messaging and no-microphone/no-voice statements.
- No API call, CORS change, cookie, CSRF, MFA, session, or audit behavior is
  introduced.

**BLOCKED:** If a reproduced defect cannot be fixed without authorization to
touch auth/security, database, API, or infrastructure, stop and escalate rather
than working around it.

## 11. Testing and Acceptance Criteria

### Automated

Run only after approval:

```powershell
Set-Location apps/mobile
dart format --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
```

**Acceptance thresholds:**

- Formatting: exit 0, no unintended file changes.
- Analysis: exit 0 or findings explicitly classified and not caused by/left
  hidden by this phase.
- Widget tests: exit 0 for the final source.
- Eight widget tests or expanded replacement tests must cover final navigation
  and language behavior.

### Manual/visual

For each of 9 screens x 2 locales x 2 viewport classes:

- English text is English.
- Arabic text is Arabic.
- Direction matches locale.
- Primary controls are visible and usable.
- No overflow/clipping/ambiguous navigation.
- Local/demo boundaries remain clear.
- No voice, payment, gift, or account operation is falsely presented.

This creates 36 evidence cells. Every cell must be PASS or NOT VERIFIED.
No "PASS" is inferred from filename or pixel dimensions.

### Not required for this phase

- Native Android/iOS runtime
- Emulator/simulator matrix
- Backend E2E tests
- Database tests
- Security/auth tests
- Web/Admin tests
- Production build or store verification

## 12. Risks and Recovery Strategy

| Risk                                                     | Probability | Impact | Mitigation                                                      | Detection                          | Recovery                                                                   |
| -------------------------------------------------------- | ----------- | ------ | --------------------------------------------------------------- | ---------------------------------- | -------------------------------------------------------------------------- |
| Screenshot filename does not match actual locale/content | High        | Medium | Human visual inspection and report labels                       | Compare visible text and direction | Replace only approved screenshot; mark NOT VERIFIED                        |
| Final source differs from screenshot source              | Medium      | High   | Hash source before and after; keep screen route/locale metadata | Source/screenshot mismatch review  | Recapture after final source                                               |
| Widget test has a stale assertion                        | Medium      | High   | Re-run and inspect failure                                      | Command exit/diagnostic            | Update only expectation backed by intended UI behavior                     |
| UI fix expands scope                                     | Medium      | High   | Stop and classify any feature/API request as separate phase     | Changed-file review                | Revert only the Phase 2.4.1 edit if owner approves; no destructive reset   |
| Generated caches muddy source state                      | Medium      | Low    | Document cache/build output; do not count generated files       | File inventory/hash                | Remove only generated temporary output created by this task after approval |
| Native platform divergence                               | High        | Medium | Explicitly mark native NOT VERIFIED                             | No device/emulator evidence        | Add later phase with approved devices                                      |
| Git diff unavailable                                     | Verified    | Medium | Use file SHA-256 before/after                                   | Hash inventory                     | Keep report and file list; do not claim Git provenance                     |
| Screenshot replacement loses prior evidence              | Medium      | Medium | Preserve previous artifacts until the new set passes review     | Compare file names/counts          | Restore prior artifact only with explicit approval; no broad deletion      |

No destructive database rollback or user-data rollback is proposed.

## 13. Expected File Changes

**PROPOSED:** The report itself will remain outside implementation scope.
If approved, likely change locations are:

- `apps/mobile/test/widget_test.dart`
- existing page files under `apps/mobile/lib/features/*/presentation/`
- `apps/mobile/lib/core/router/app_router.dart`
- `apps/mobile/lib/core/state/app_locale_controller.dart`
- `apps/mobile/lib/core/localization/app_strings.dart`
- `apps/mobile/lib/core/theme/app_theme.dart`
- `apps/mobile/lib/core/theme/design_tokens.dart`
- `apps/mobile/lib/shared/widgets/app_shell.dart`
- `apps/mobile/lib/shared/widgets/amir_components.dart`
- `docs/phase-2.4.1/screenshots/...`
- `docs/phase-2.4.1/PHASE_2_4_1_VISUAL_QA_REPORT.md`

No exact source edit is confirmed until a defect is reproduced.

**MUST NOT change:**

- API source/configuration
- Prisma schema/migrations
- database or Docker resources
- environment files/secrets
- package manifests/lockfiles
- Web/Admin
- auth, wallet/payment, gift, LiveKit, Socket.IO implementations

## 14. Required User Approvals

| Decision                          | Available options                                                 | Recommendation                                                | Consequence                                          |
| --------------------------------- | ----------------------------------------------------------------- | ------------------------------------------------------------- | ---------------------------------------------------- |
| Resume Phase 2.4.1                | Approve / defer                                                   | Approve only if Flutter UI close-out is current priority      | Unlocks bounded Flutter QA tasks                     |
| Allow source/test edits           | Yes/no                                                            | Allow only reproduced UI defects                              | Prevents speculative redesign or scope expansion     |
| Allow screenshot replacement      | Replace selected images / keep all existing and mark NOT VERIFIED | Replace only failing or unverified images with fresh evidence | Preserves existing artifacts and improves provenance |
| Permit Flutter cache/build writes | Yes/no                                                            | Allow cache/build output; require inventory                   | Enables format/analyze/test                          |
| Native test scope                 | Chrome/Windows only or add emulator/device                        | Start with Chrome/Windows; native remains separate approval   | Avoids claiming native Android/iOS verification      |

No approval is implied for implementation of authentication or backend phases.

## 15. Final Readiness Assessment

**VERIFIED:** Phase 2.5 exists and recommends Phase 2.4.1 exactly.

**VERIFIED:** Phase 2.4.1 prerequisites are content-specific and currently
partially evidenced:

- Flutter source exists.
- Test file exists.
- 36 screenshots exist.
- QA report is missing.
- Test rerun result is missing.
- Screenshot content/locale was not verified.
- No Git diff capability is available.

**BLOCKED:** The phase is not ready to execute until explicit owner approval
is given for resume/edit/screenshot/test state.

**PROPOSED:** Once approved, start only T1-T4 to establish source, format,
analysis, and test provenance before visual capture. If T4 fails, stop UI
close-out before screenshot replacement and report the exact failure.

**RECOMMENDATION:** Phase 2.4.1 is the correct immediate next phase.
Authentication remains blocked and must not be started as a substitute.

## 16. PASS / FAIL / NOT VERIFIED Checklist

| Check                                                | Result                                     |
| ---------------------------------------------------- | ------------------------------------------ |
| Phase 2.5 report exists                              | PASS                                       |
| Exact next-phase recommendation identified           | PASS                                       |
| Prerequisites independently inspected                | PASS                                       |
| Current Flutter source/test state inspected          | PASS                                       |
| Database/secret-free planning scope                  | PASS                                       |
| Phase 2.4.1 implementation approval available        | FAIL/BLOCKED                               |
| Screenshot content and locale independently verified | NOT VERIFIED                               |
| Widget suite rerun after assertion correction        | NOT VERIFIED                               |
| Git diff baseline available                          | NOT VERIFIED                               |
| This report authorizes implementation                | FAIL — explicit "no implementation" status |

**Final statement:** This document proposes Phase 2.4.1 as the next development
phase and records the approval gates, but implementation remains blocked until
owner approval.
