# B0 Task 31 — Read-Only Review and Android Debug Readiness Report

**Assessment date:** 2026-12-09  
**Mode:** Strictly read-only source/configuration review  
**Executive result:** **BLOCKED** for a controlled Android debug connectivity test  
**Tests/builds/runtime/network checks:** **NOT RUN**

## Executive result

Task30’s source foundation is generally sound:

- The API host defaults to `127.0.0.1`; validation accepts only that exact literal. The validated value is passed to `app.listen(port, host)`.
- The health diagnostic calls only `GET /api/liveness`, does nothing until tapped, presents sanitized status labels, has request timeouts and throttling, and is omitted from the app route/settings UI when `kDebugMode` is false.
- Existing generic Dio timeout defaults remain unchanged.

The Android test is **not ready**:

- The Task28 firewall rules were not applied; historical Task28 report says firewall enumeration was inaccessible in the non-elevated session. PostgreSQL and Redis published ports remain **POTENTIALLY LAN-EXPOSED**; firewall containment is **NOT VERIFIED**.
- Historical Wi-Fi profile is **Public**. This audit did not query live networking, and trusted-network status remains **NOT VERIFIED**.
- API LAN binding remains disabled; current API source only accepts loopback.
- Android debug/profile source manifests declare `INTERNET`, but the main manifest does not. Effective merged debug/release manifests were not built or inspected; release network permission is not established by the app’s main manifest.
- Effective Android target SDK is inherited from Flutter and is not pinned in the app’s Gradle source. Cleartext behavior cannot be concluded for the effective target from this source-only review.
- The diagnostic uses HTTP by default via `API_BASE_URL`; no cleartext exception exists. On a physical phone, `localhost` is the phone, not Windows.

**No network safety claim is made.** No source change, build, service start, network request, Docker/firewall query, device test, or operating-system change occurred.

## 1. Task30 API implementation review

Reviewed [environment.validation.ts](../../apps/api/src/config/environment.validation.ts), [main.ts](../../apps/api/src/main.ts), [environment.validation.spec.ts](../../apps/api/src/config/environment.validation.spec.ts), and [app.module.ts](../../apps/api/src/app.module.ts).

| Requirement | Finding | Status |
|---|---|---|
| Default host is exactly `127.0.0.1` | `DEFAULT_API_HOST` is `127.0.0.1`; missing, blank, or whitespace-only `API_HOST` resolves to that default. | **PASS** |
| Only approved literal accepted | Parser trims input, then requires exact equality with `127.0.0.1`. Thus `0.0.0.0`, `::`, `localhost`, IPv6 loopback, LAN IPs, other aliases, and arbitrary hostnames are rejected. | **PASS** |
| Invalid-host error does not echo the supplied value | Error text is a fixed message and does not interpolate the input. | **PASS** |
| Host is passed to listener | `main.ts` reads `apiHost` from `ConfigService` and calls `app.listen(port, host)`. Its fallback is also `127.0.0.1`. | **PASS** |
| No alternate host-config bypass | `AppModule` supplies `validateEnvironment` as the `ConfigModule` validator. Source search found no other `API_HOST` consumer or alternate listener. The fallback in `main.ts` remains loopback-safe. | **PASS** |
| Existing port behavior preserved | `API_PORT` parsing/default and use of `apiPort` are unchanged. | **PASS** |
| CORS, routes, middleware, health, and error handling preserved | `main.ts` retains existing CORS callback, `/api` prefix, global exception filter, validation pipe, Swagger gate, and startup logic; only the host argument was added. | **PASS** |
| Tests for accepted/rejected hosts | Tests cover default, explicit loopback, `0.0.0.0`, `::`, one LAN address, and `localhost`. The exact-equality implementation also rejects arbitrary hostnames. | **PASS** for tested cases; arbitrary-hostname test coverage **NOT VERIFIED** |
| Tests verify error non-disclosure | The source error is fixed, but no test asserts the supplied invalid value is absent from the message. | **NOT VERIFIED by a focused test** |

No API tests were executed in this audit. **API_HOST remains loopback-only; no LAN binding is enabled.**

## 2. Flutter diagnostic security review

Reviewed [main.dart](../../apps/mobile/lib/main.dart), [app_config.dart](../../apps/mobile/lib/core/config/app_config.dart), [dio_client.dart](../../apps/mobile/lib/core/data/dio_client.dart), [api_liveness_probe.dart](../../apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart), [health_diagnostic_page.dart](../../apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart), [app_router.dart](../../apps/mobile/lib/core/router/app_router.dart), [settings_page.dart](../../apps/mobile/lib/features/settings/presentation/settings_page.dart), [app_strings.dart](../../apps/mobile/lib/core/localization/app_strings.dart), the diagnostic/router/widget tests, and [fake_dio_adapter.dart](../../apps/mobile/test/support/fake_dio_adapter.dart).

| Check | Finding | Status |
|---|---|---|
| Request path and method | Probe issues a Dio `GET` to `/api/liveness` only. No other path or method is used by the diagnostic. | **PASS** |
| Automatic requests | No request occurs in app startup, route construction, page initialization, or ordinary navigation. The user must tap the diagnostic button. | **PASS** |
| Release visibility | Route registration is conditional on `kDebugMode`; Settings entry is also guarded; page returns `SizedBox.shrink()` if not debug. | **PASS** in source; release artifact/build verification is **NOT RUN** |
| Raw data exposure | Dio exceptions are mapped to status enums. UI strings do not interpolate exception messages, response bodies, headers, credentials, URL/environment values, or personal data; there are no diagnostic logs. | **PASS** for Dio exceptions; unexpected non-Dio behavior **NOT VERIFIED** |
| Response parser | Accepts only a JSON object with `status == "ok"` and a parseable string timestamp; malformed JSON, non-object bodies, wrong status, missing/invalid timestamp are rejected. | **PASS** |
| Timeout classification | Connection, send, and receive timeouts map to `Timeout`. Probe has 3-second connect and 5-second receive timeouts. | **PASS** |
| Connection failure classification | Other Dio failures without a response map to `Connection failed`; HTTP/bad-response failures map to `Invalid response`. | **PASS** |
| Concurrent requests | `_checking` guard and disabled button prevent a second in-flight request. | **PASS** |
| Cooldown | A five-second timer disables repeat taps; timer is canceled when page is disposed. | **PASS** |
| Demo-feature isolation | No demo screens or local demo data are connected to the client or probe. | **PASS** |
| Existing Dio defaults | `createApiClient` defaults remain 15-second connect and 30-second receive timeout; the probe opts into shorter values. | **PASS** |
| Offline test coverage | Tests use `FakeDioAdapter`; they cover valid/malformed/unexpected responses, endpoint selection, connection failure, timeout, HTTP error, on-demand behavior, throttling, and sanitized display. | **PASS** — test source reviewed; execution **NOT RUN** |

**Residual caveat:** `ApiLivenessProbe.check()` catches `DioException` only. An unexpected non-Dio exception would propagate to Flutter’s async error handling rather than becoming a sanitized status. The diagnostic page still does not render that exception text itself, but debug runtime logging behavior for such an unexpected exception is **NOT VERIFIED**. No unexpected exception path is tested.

## 3. Android debug transport readiness

Reviewed the main/debug/profile manifests, [app/build.gradle.kts](../../apps/mobile/android/app/build.gradle.kts), [settings.gradle.kts](../../apps/mobile/android/settings.gradle.kts), [gradle.properties](../../apps/mobile/android/gradle.properties), and Flutter package configuration. No Android network security configuration file was found in the project source.

| Question | Finding | Status |
|---|---|---|
| Where is `INTERNET` declared? | It appears in `src/debug/AndroidManifest.xml` and `src/profile/AndroidManifest.xml`; it is absent from `src/main/AndroidManifest.xml`. | **PASS** for source inventory |
| Do debug builds declare Internet permission? | Yes, the debug source-set manifest declares it. Manifest-merger output was not generated or inspected. | **PASS** at source level; merged result **NOT VERIFIED** |
| Is release Internet permission established? | Not by the app’s main manifest. A dependency manifest could contribute a permission, but that was not established here. Release merged manifest was not inspected. | **NOT VERIFIED**; release networking is not demonstrated |
| Effective target SDK? | `targetSdk = flutter.targetSdkVersion`; exact effective value is not pinned in the app Gradle file. | **NOT VERIFIED** |
| Is cleartext denied by default? | If effective target is API 28+, Android’s default policy denies cleartext unless an applicable policy permits it. Since the effective target and merged manifest were not checked, the actual policy is **NOT VERIFIED**. |
| Broad cleartext exception? | No `usesCleartextTraffic`, `networkSecurityConfig`, or cleartext exception was found in inspected app source. | **PASS** |
| Is debug HTTP likely to need extra configuration? | Yes, if the debug build uses the current HTTP URL and effective Android policy blocks cleartext. A narrowly scoped debug-only network-security configuration or local HTTPS may be required. | **BLOCKED** pending an authorized transport decision |
| Can debug-only policy avoid release weakening? | In principle, Android source-set-specific debug manifest/resources can scope a policy to debug. The project has no such policy now; merged debug/release behavior would need verification after a separately authorized implementation. | **NOT VERIFIED** |

The current `API_BASE_URL` default remains `http://localhost:3001`. On a physical phone, `localhost` refers to that phone, not the Windows computer. A future test must use the currently verified Windows LAN address and requires separately approved API LAN binding and firewall policy.

No Android build, manifest merge, or device install was run.

## 4. iOS and iPad configuration

Reviewed [Info.plist](../../apps/mobile/ios/Runner/Info.plist), Xcode [project.pbxproj](../../apps/mobile/ios/Runner.xcodeproj/project.pbxproj), and the checked-in Flutter xcconfig files.

| Item | Finding | Status |
|---|---|---|
| Local-network usage description | No `NSLocalNetworkUsageDescription` entry found. | **BLOCKED** for a future local-network test until reviewed/configured |
| ATS configuration | No `NSAppTransportSecurity` dictionary or explicit ATS exception found. | **PASS** — no insecure exception present |
| Insecure transport exceptions | None found in inspected iOS source. | **PASS** |
| iPad support | Xcode target includes `TARGETED_DEVICE_FAMILY = "1,2"` and Info.plist contains iPad orientations. | **PASS** for declared target; runtime/layout **NOT VERIFIED** |
| Build/runtime verification | Xcode/macOS build, signing, native networking/plugin resolution, and local-network prompt behavior require macOS/Xcode and, for actual permission/connectivity behavior, an iOS device. | **NOT RUN** |

Do not disable ATS or accept arbitrary certificates. Future iOS local API testing needs an approved TLS/debug transport design, local-network privacy description, and validation on a physical device.

## 5. Network and Docker safety boundary

Only the existing [Task27 report](TASK27_SAFE_LOCAL_NETWORK_ISOLATION_AND_ANDROID_HEALTH_TEST_PREPARATION.md) and [Task28 report](TASK28_WINDOWS_FIREWALL_CONTAINMENT_REPORT.md) were used as historical evidence. No live network, interface, firewall, listener, or Docker query was made.

| Item | Retained status |
|---|---|
| Windows Wi-Fi profile | Last recorded **Public**; current profile/trust **NOT VERIFIED** |
| PostgreSQL/Redis published ports | Last recorded as all-interface published; **POTENTIALLY LAN-EXPOSED** |
| Firewall containment | Task28 rules were not applied; containment **NOT VERIFIED** |
| API LAN binding | **Disabled**; current source accepts only `127.0.0.1` |
| Physical-device connectivity | **NOT VERIFIED** |
| Network safety | **NOT VERIFIED** — no claim that the network is safe or that ports are unreachable |

## 6. Findings by status

### PASS

- API host source defaults to loopback, rejects non-loopback hosts, and passes the validated host to `app.listen`.
- Existing API port, CORS, routes, middleware, and health setup remain present in source.
- Health probe is explicit, user-triggered, liveness-only, throttled, and does not render raw Dio errors.
- No broad Android cleartext or iOS ATS exception exists in inspected source.
- iPad is declared as a supported device family in the Xcode project.

### BLOCKED

- **BLOCKED:** A controlled Android connectivity test is not ready because network containment is unresolved and API LAN binding is intentionally disabled.
- **BLOCKED:** Current diagnostic’s default `localhost` URL cannot address the Windows host from a physical Android device.
- **BLOCKED:** Android HTTP test transport is unresolved; there is no debug-only cleartext policy, and the effective target SDK is unknown.
- **BLOCKED:** iOS local-network test configuration lacks a local-network usage description and has not been validated on device.

### NOT VERIFIED

- Effective Android target SDK and actual merged debug/release manifests.
- Release binary visibility of the diagnostic route.
- Whether a release merged manifest includes Android Internet permission; the main manifest itself does not declare it.
- Unexpected non-Dio exception handling/log exposure.
- Current Wi-Fi trust/profile, firewall rules, Docker port reachability, API runtime, and device-to-host connectivity.

### NOT RUN

- All unit/widget tests, builds, API starts, listener checks, HTTP requests, Android/iOS builds or installs, device tests, Docker/database operations, and live OS/network checks.

## 7. Minimum remaining prerequisites for a future Android test

1. **Resolve Task28 containment first:** owner opens a normal elevated PowerShell session, verifies existing rule state, then separately authorizes narrowly scoped PostgreSQL/Redis blocks. Configuration verification alone is insufficient; any safe off-device reachability verification needs its own authorization.
2. **Verify network trust and current address:** owner confirms the Wi-Fi is trusted, remains mindful that its last recorded profile is Public, and rechecks the Windows LAN IP. This audit intentionally did not re-query it.
3. **Approve the API exposure design:** add a separately reviewed LAN opt-in while preserving loopback as the default. The current `API_HOST` validator must remain unchanged until that approval; setting an environment value cannot enable LAN now. Permit only the API port and approved interface/subnet; no router forwarding or public tunnel.
4. **Resolve Android transport:** choose local HTTPS or implement a narrowly scoped debug-only HTTP policy after the target/manifest behavior is verified. Keep release ATS/network security strict. Confirm release Internet permission separately before any production networking.
5. **Authorize one-device test preparation:** verify the merged debug manifest and effective target SDK, then separately authorize Android debug build/install and a single liveness request. A physical-device URL must use the revalidated Windows LAN address, not `localhost`.
6. **Keep scope limited:** a successful liveness response proves API-process reachability only. It does not prove PostgreSQL/Redis readiness, authentication, messaging, realtime, or voice functionality.

## 8. Next-task recommendation

**Immediate next task:** resume **Task28 — Narrow Windows Firewall Containment** from an owner-launched elevated session; confirm rule state and exact scope before applying anything. Do not start the API or Android test while that gate is unresolved.

After that gate and a separate owner decision on trusted Wi-Fi/API-only exposure, authorize **Task32 — Android Debug Transport and Single-Device Liveness Test Preparation**. Scope it to merged-manifest verification, safe debug-only transport configuration or HTTPS, an explicitly approved API LAN binding/firewall policy, and one Android liveness smoke test. Do not include production deployment or real account/messaging functionality.

## 9. Explicit boundary confirmation

**PASS — read-only boundary observed.**

- No source files were modified.
- No services or listeners were started.
- No network requests were made.
- No Docker or database operations were performed.
- No firewall or operating-system settings were changed.
- No dependencies were installed or downloaded.
- No device builds, installs, or tests were performed.
- No environment files, credentials, tokens, private keys, or secrets were read.

Only this requested Task31 report is to be created. Physical-device connectivity remains **NOT VERIFIED**; network containment remains **NOT VERIFIED**; B0 is not complete.
