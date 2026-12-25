# B0 Task 30 — Safe Local API Binding and Health Probe Report

**Date:** 2026-12-09  
**Status:** **PASS WITH LIMITATIONS** — source foundation implemented; no LAN or device test  
**Services/listeners started:** **NOT RUN**

## Summary

The API now has a validated `API_HOST` setting that defaults to `127.0.0.1` and currently accepts only that loopback address. Wildcard binds (`0.0.0.0`, `::`) and all non-loopback hosts are rejected. `main.ts` passes the validated host to Nest’s `app.listen`.

The Flutter app now has an on-demand `/api/liveness` diagnostic in debug builds only. It displays the requested five states, uses a 3-second connect timeout and 5-second receive timeout, prevents concurrent/repeated taps with a five-second cooldown, and renders only sanitized status text. It does not display the API URL or raw exception details and does not send credentials or demo data.

The app remains a local preview. The API was not started, no listener was opened, and physical-device connectivity was not tested. No LAN binding is enabled.

## Changed files

| File | Change |
|---|---|
| [environment.validation.ts](../../apps/api/src/config/environment.validation.ts) | Added `apiHost` to validated config; defaults to `127.0.0.1` and rejects every other host until a separately approved implementation changes the allowlist. |
| [main.ts](../../apps/api/src/main.ts) | Binds using validated `apiHost` and the existing `apiPort`; routes, CORS, middleware, health behavior, and error handling are unchanged. |
| [environment.validation.spec.ts](../../apps/api/src/config/environment.validation.spec.ts) | Added default-host and invalid/non-loopback host tests. |
| [dio_client.dart](../../apps/mobile/lib/core/data/dio_client.dart) | Preserved existing 15/30-second defaults while allowing the diagnostic to request shorter timeouts. |
| [api_liveness_probe.dart](../../apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart) | Added strict liveness-response parsing and sanitized connection/timeout/invalid-response classification. |
| [health_diagnostic_page.dart](../../apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart) | Added a debug-only, tap-to-run health screen with cooldown and sanitized status labels. |
| [app_router.dart](../../apps/mobile/lib/core/router/app_router.dart) | Registers the diagnostic route only when `kDebugMode` is true. |
| [settings_page.dart](../../apps/mobile/lib/features/settings/presentation/settings_page.dart) | Adds a debug-only entry to the diagnostic. |
| [app_strings.dart](../../apps/mobile/lib/core/localization/app_strings.dart) | Adds English/Arabic diagnostic labels. |
| [api_liveness_probe_test.dart](../../apps/mobile/test/features/diagnostics/data/api_liveness_probe_test.dart) | Tests response parsing and connection/timeout/HTTP error classification using a fake Dio adapter. |
| [health_diagnostic_page_test.dart](../../apps/mobile/test/features/diagnostics/presentation/health_diagnostic_page_test.dart) | Tests on-demand request behavior, throttling, visible success state, and sanitized failures. |
| [app_router_test.dart](../../apps/mobile/test/core/router/app_router_test.dart) | Tests that the debug route is omitted when diagnostics are disabled. |
| [widget_test.dart](../../apps/mobile/test/widget_test.dart) | Adds a check that the settings entry follows debug-mode visibility. |

No `.env`, platform manifest, iOS property list, Firewall, Docker, or network configuration was changed.

## API host binding and validation

- `API_HOST` defaults to `127.0.0.1`.
- For this task, validation accepts only the exact loopback literal `127.0.0.1`. It rejects `0.0.0.0`, `::`, `localhost`, and private/LAN interface addresses.
- Invalid-host errors do not echo the configured value.
- A future LAN bind requires a separately approved source/configuration change; setting an environment value alone cannot enable it now.
- `API_PORT` behavior is unchanged.

**Result: PASS** for loopback-only source configuration. Binding behavior was type-checked and unit-tested, but the API was not started.

## Flutter diagnostic behavior and security

- It calls only `GET /api/liveness`, and only after the user taps the debug-only control.
- Statuses: **Not checked**, **Connected**, **Connection failed**, **Timeout**, and **Invalid response** (localized English/Arabic).
- A response is Connected only when it is a JSON object with `status: "ok"` and a parseable timestamp.
- The diagnostic uses 3-second connect and 5-second receive timeouts. The normal Dio client defaults remain unchanged.
- While a request is running, the control is disabled. After a request, a five-second cooldown prevents rapid repeated taps.
- Dio exceptions are reduced to a status enum. Raw messages, response bodies, headers, credentials, API base URL, environment values, and personal data are not displayed or logged.
- No request is made automatically on app launch, and existing demo screens/data are not wired to the API.
- The route is included only when `kDebugMode` is true, the Settings entry is also guarded by `kDebugMode`, and the page renders no content outside debug mode.

**Result: PASS** for implemented source behavior. Release behavior is guarded and unit-tested through the route builder, but no release build was run.

## Platform transport requirements still outstanding

No broad cleartext or ATS exception was added.

- [Android main manifest](../../apps/mobile/android/app/src/main/AndroidManifest.xml) does not declare Internet permission; debug/profile manifests do. The effective merged release manifest was not built or inspected.
- Android has no explicit `usesCleartextTraffic` or custom network security configuration in the inspected manifests. A future health-only HTTP test may need a narrowly scoped **debug-only** policy; use HTTPS where practical and do not add a release exception.
- [iOS Info.plist](../../apps/mobile/ios/Runner/Info.plist) has no local-network usage description or ATS exception. Future iOS local-network permission and transport behavior must be validated on-device; do not disable ATS or trust arbitrary certificates.
- `API_BASE_URL` still defaults to `http://localhost:3001`. On a physical phone/tablet, localhost is that device, not the Windows PC. A future authorized test must supply the revalidated Windows LAN address. This source change does not enable that LAN binding.

## Tests and checks executed

| Command/check | Result |
|---|---|
| `pnpm --filter api test -- src/config/environment.validation.spec.ts` | **PASS** — 1 file, 11 tests passed. Test-mode safety checks were used; service URL variables were removed only from the child test process without reading their values. |
| `pnpm --filter api exec tsc --noEmit --project tsconfig.json` | **PASS** |
| `pnpm --filter api exec oxlint --type-aware src/config/environment.validation.ts src/main.ts src/config/environment.validation.spec.ts` | **PASS** |
| `dart analyze` on changed Flutter source/tests | **PASS** — no issues found. |
| `flutter test --no-pub` on the new diagnostic/router tests and existing `widget_test.dart` | **PASS** — all 20 tests passed; the fake Dio adapter prevented network access. |

The first Flutter widget-test run found an ink/Material assertion from the new Settings tile, which caused two widget tests to fail. The tile was wrapped in a transparent `Material` and the full focused Flutter test command was rerun successfully.

No dependency restore or download was run.

## Remaining blockers

1. **Network containment is unresolved.** Task28’s PostgreSQL/Redis Firewall rules were not applied; the last recorded Wi-Fi profile was Public and the Docker-published database/cache ports remain potentially LAN-exposed with reachability not verified. Do not start the API for LAN access until the owner completes the separate containment task.
2. **LAN binding is intentionally disabled.** `API_HOST` cannot be set to the Windows Wi-Fi address until separately reviewed and approved.
3. **Runtime readiness is unverified.** `/api/liveness` does not require PostgreSQL or Redis; `/api/readiness` does. Neither endpoint was called, and no service was started.
4. **No business API exists yet.** Authentication, registration, messaging, persistence, real-time, and voice functionality remain unimplemented; this diagnostic does not test them.
5. **iOS device testing requires macOS/Xcode or a separately evaluated remote macOS route**, plus signing and local-network/transport validation.
6. **Physical devices have not been tested.** No Android/iOS build, install, or network request occurred.

## Security review and boundary confirmation

**PASS WITH LIMITATIONS.** The API is source-configured to bind only to IPv4 loopback; there is no LAN opt-in in this change. The health probe is debug-only, user-triggered, throttled, time-bounded, liveness-only, and does not expose raw error details. No broad Android cleartext or iOS ATS exception was introduced. No authentication, messaging, WebSocket, voice, or demo-data integration was added.

No API, Docker, PostgreSQL, or Redis service was started. No network listener was opened, no Firewall/network setting was changed, and no device or external network was contacted. Physical-device connectivity remains **NOT VERIFIED**.
