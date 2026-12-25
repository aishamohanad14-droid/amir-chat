# B0 Task 34 — Android Debug Build Readiness and Release Safety Audit

**Assessment date:** 2026-12-09  
**Mode:** Strictly read-only source and configuration audit  
**Overall assessment:** **PASS WITH LIMITATIONS** for source-level debug diagnostic; **BLOCKED** for a controlled physical-device LAN test and production Release readiness  
**Builds, manifest processing, device tests:** **NOT RUN**

## 1. Executive assessment

The source contains an on-demand liveness diagnostic guarded by `kDebugMode` in the Settings entry, route list, page UI, and request handler. The probe sends only `GET /api/liveness`, has 3-second connect and 5-second receive timeouts, validates the expected status/timestamp shape, maps Dio errors to sanitized UI statuses, and has no automatic startup request or retry configuration. Existing tests use a fake Dio adapter; they were inspected but not run.

The app is **not ready for an authorized physical-device Wi-Fi test**:

- The compile-time API URL defaults to `http://localhost:3001`, which points to the device itself on a physical Android device. The setting is a raw string with no URL parsing or validation.
- The API remains intentionally loopback-only (`127.0.0.1`) under Task30. No LAN binding is enabled.
- The app has no cleartext exception or Android network-security configuration in the inspected source. The effective target SDK is inherited from Flutter and is **UNKNOWN**; the actual cleartext policy is therefore **NOT VERIFIED**.
- `INTERNET` is declared in Debug and Profile source manifests, but not Main. Release permission and all merged-manifest behavior are **NOT VERIFIED**.
- Windows network containment and trusted Wi-Fi conditions remain unresolved in the historical Task27–Task32A evidence.

Release cannot be considered production-ready from source:

- The Release build type explicitly uses the Debug signing configuration. A production signing configuration is not shown and requires owner action.
- Demo users, rooms, moments, gifts, and local repositories are used by non-debug app screens; these are not guarded as Debug-only and would remain part of the app’s preview behavior unless separately replaced.
- Release manifest merging, target SDK, effective permissions, diagnostic route absence in a built artifact, and Release signing were not verified.

**No Release artifact safety claim is made.** No source or configuration was changed, and no build, install, emulator, ADB, service, network, or device operation was performed.

## 2. Files inspected

### Android source/configuration

- `apps/mobile/android/app/src/main/AndroidManifest.xml`
- `apps/mobile/android/app/src/debug/AndroidManifest.xml`
- `apps/mobile/android/app/src/profile/AndroidManifest.xml`
- `apps/mobile/android/app/build.gradle.kts`
- `apps/mobile/android/settings.gradle.kts`
- `apps/mobile/android/build.gradle.kts`
- `apps/mobile/android/gradle/wrapper/gradle-wrapper.properties`

Only the Main, Debug, and Profile manifests were found under `apps/mobile/android/app/src`; no flavor-specific manifest was found. No `local.properties`, keystore, environment file, or secret was read.

### Flutter source and focused test source

- `apps/mobile/lib/main.dart`
- `apps/mobile/lib/core/config/app_config.dart`
- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/lib/core/router/app_router.dart`
- `apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart`
- `apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart`
- `apps/mobile/lib/features/settings/presentation/settings_page.dart`
- `apps/mobile/lib/features/preview/data/local_demo_data.dart`
- `apps/mobile/lib/features/home/data/home_repository.dart`
- `apps/mobile/test/core/router/app_router_test.dart`
- `apps/mobile/test/features/diagnostics/data/api_liveness_probe_test.dart`
- `apps/mobile/test/features/diagnostics/presentation/health_diagnostic_page_test.dart`

Historical Task29/31/32A reports were used only for the already-recorded API loopback, network containment, and iOS/iPad limitations. No live system evidence was gathered.

## 3. Android manifest findings

| Question | Source finding | Status |
|---|---|---|
| Main `INTERNET` permission | `src/main/AndroidManifest.xml` does not declare `android.permission.INTERNET`. | **PASS** for source inspection |
| Debug permission | `src/debug/AndroidManifest.xml` declares `android.permission.INTERNET`. | **PASS** at source level; merged Debug manifest **NOT VERIFIED** |
| Profile permission | `src/profile/AndroidManifest.xml` declares `android.permission.INTERNET`. | **PASS** at source level; merged Profile manifest **NOT VERIFIED** |
| Release permission | Main does not declare the permission; no app-specific Release manifest was found. Dependency manifests could contribute a permission. | **NOT VERIFIED**; merged Release manifest was not produced |
| Flavor-specific manifests | No flavor-specific manifest was found under the app’s `src` tree. | **PASS** for the inspected source tree |
| `usesCleartextTraffic` | No `android:usesCleartextTraffic` declaration was found in the inspected app manifests. | **PASS** for source inventory |
| Network security config | No `android:networkSecurityConfig` reference was found in the inspected app manifests. | **PASS** for source inventory |
| Debug/Release network policy difference | Debug source manifest adds Internet permission; no explicit Debug-only transport policy exists. Main has no transport exception. Dependency and merged-variant effects are unknown. | **NOT VERIFIED** for effective behavior |
| Development settings inherited by Release | The app’s Debug and Profile permission declarations are in variant source sets, not Main. Whether Release receives Internet permission or any dependency-provided settings depends on manifest merging. | **NOT VERIFIED** |

These are source-manifest conclusions only. Manifest merger output, dependency contributions, and effective Debug/Profile/Release behavior require a separately authorized Gradle manifest-processing/build task and are **NOT RUN**.

## 4. SDK and Gradle configuration findings

| Setting | Declared source value | Status |
|---|---|---|
| `minSdkVersion` | `flutter.minSdkVersion` | **UNKNOWN** — inherited from Flutter tooling; not statically pinned here |
| `targetSdkVersion` | `flutter.targetSdkVersion` | **UNKNOWN** — inherited from Flutter tooling; not statically pinned here |
| `compileSdkVersion` | `flutter.compileSdkVersion` | **UNKNOWN** — inherited from Flutter tooling; not statically pinned here |
| Android Gradle Plugin | `com.android.application` version `9.0.1` in `settings.gradle.kts` | **PASS** for declared version; dependency resolution/build **NOT RUN** |
| Gradle wrapper | `gradle-9.1.0-all.zip` in `gradle-wrapper.properties` | **PASS** for declared distribution |
| Kotlin Gradle plugin | `org.jetbrains.kotlin.android` version `2.3.20` in `settings.gradle.kts` | **PASS** for declared version |
| Java compatibility | Source/target compatibility set to Java 17 | **PASS** for source configuration |
| Kotlin bytecode target | `JvmTarget.JVM_17` | **PASS** for source configuration |
| Namespace | `com.amirchat.mobile` | **PASS** |
| Application ID | `com.amirchat.mobile` | **PASS** |
| Build types | Release is explicitly configured; Debug uses Android’s default build type configuration. | **PASS** for source inspection |
| Product flavors | No `productFlavors` block is present in the inspected app Gradle file. | **PASS** for source inspection |
| Release signing | Release explicitly references `signingConfigs.getByName("debug")`; no production keystore/signing configuration is shown. | **BLOCKED** for production distribution |
| NDK version | `flutter.ndkVersion` | **UNKNOWN** — inherited from Flutter |

No Gradle command was run, no dependencies were resolved, and no compatibility/build-success claim is made. The Flutter SDK version and inherited SDK values were not obtained from `local.properties` or a generated build.

## 5. API configuration and diagnostic-screen findings

### API base URL and client

- `AppConfig.apiBaseUrl` reads the compile-time `API_BASE_URL` string and defaults to `http://localhost:3001`.
- The value is not parsed or validated as a URI; there is no scheme, hostname, port, or loopback guard in `AppConfig`.
- `createApiClient` passes the URL into Dio and sets default connect/receive timeouts to 15/30 seconds. It adds no custom authentication headers, tokens, interceptors, retry policy, or request/response logging in the inspected source.
- The probe overrides those timeouts to 3 seconds connect and 5 seconds receive. No explicit send timeout is set.
- Repository search found no `createApiClient` use outside the diagnostic probe. Existing demo features do not call the API client.

**Address behavior:**

- **Physical Android:** `localhost` resolves to the device itself, not Windows. The current default cannot reach a Windows-hosted API.
- **Emulator:** a host alias such as `10.0.2.2` may be available for a particular Android Emulator configuration, but must not be assumed for every emulator type. No emulator configuration or availability was checked.
- **USB reverse forwarding:** could be considered later as a separately authorized transport while preserving a loopback-only API bind; it was not configured or tested.
- **LAN:** would require an explicitly approved API LAN design and address. The API currently accepts only `127.0.0.1`; do not change that under this audit.

### Diagnostic screen and request behavior

| Check | Source finding | Status |
|---|---|---|
| Debug-only Settings entry | Settings renders the diagnostic entry only under `if (kDebugMode)`. | **PASS** at source level |
| Debug-only route | `debugHealthRoutes` returns no route when disabled; `appRouter` registers it with `enabled: kDebugMode`. | **PASS** at source level |
| Debug-only page/request guard | The page returns an empty widget outside Debug; `_checkHealth` also returns before a request when `!kDebugMode`. | **PASS** at source level |
| Release artifact exclusion | No route is registered in Release source behavior, but the diagnostic page is still imported by the router source. Tree-shaking, compiled symbols, and runtime artifact behavior were not inspected. | **NOT VERIFIED** at artifact level |
| Request method/path | Probe uses Dio `GET` with `/api/liveness` only. | **PASS** |
| Manual-only behavior | No call occurs from `main`, route construction, page initialization, or app startup. User must tap the button. | **PASS** |
| Credentials/personal/demo data | No request body or application credential/header is configured by the probe/client; the liveness request does not read or send demo objects. | **PASS** for inspected request path |
| Response validation | Accepts JSON only when it is a map with `status == "ok"` and a parseable timestamp string; malformed, non-map, or unexpected status responses are rejected. | **PASS** |
| Error display | Dio timeouts map to Timeout; response/bad-response errors map to Invalid response; other Dio errors map to Connection failed. The page displays localized status strings, not raw Dio messages or response bodies. | **PASS** for Dio exception paths |
| Timeouts | 3-second connect and 5-second receive timeouts for the probe. | **PASS** for configured values |
| Request throttling | One request at a time; button is disabled while checking. A 5-second timer begins at request start and prevents quick repeats. If the request lasts longer than that interval, another user tap may be available immediately after it finishes; there is still no automatic retry. | **PASS WITH LIMITATIONS** |
| Automatic retries | No retry interceptor or retry loop is configured in the inspected client/probe. | **PASS** for source inspection |
| Logging | No explicit log/print statement is present in the inspected diagnostic/client path. The probe catches `DioException` only; an unexpected non-Dio exception propagates through the async handler and could be reported by Flutter’s debug error handling. Exact runtime logging is **NOT VERIFIED**. | **PASS WITH LIMITATIONS** |
| Offline test evidence | Focused tests use fake Dio adapters and assert on-demand behavior, liveness path, parsing, and sanitized Dio errors. | **PASS** for test-source inspection; execution **NOT RUN** |

The route test verifies the helper returns no route when diagnostics are disabled; it does not prove a Release artifact omits diagnostic code. No build was authorized.

## 6. HTTP/HTTPS and cleartext assessment

- **Current transport:** default `API_BASE_URL` uses HTTP (`http://localhost:3001`).
- No cleartext exception or network-security configuration is present in the inspected app manifests.
- `targetSdk` is inherited from Flutter and is **UNKNOWN**. If the effective target is API 28 or later, Android’s default cleartext policy generally denies HTTP unless an applicable policy permits it. The actual merged target and effective policy are **NOT VERIFIED**.
- Since the diagnostic’s default uses HTTP and there is no source-level exception, a future Debug HTTP test may be blocked by Android’s effective transport policy. Do not infer the result without the effective target and merged variant configuration.
- **RECOMMENDED future physical-device transport:** local HTTPS with a certificate whose SAN matches the exact approved host/IP. Keep any private development CA/trust configuration limited to Debug, preserve normal certificate/hostname validation, and do not distribute the CA private key.
- **ALTERNATIVE, REQUIRES SEPARATE APPROVAL:** for one liveness-only request on an independently verified trusted network, a narrowly host-scoped Debug-only HTTP policy could be considered if local HTTPS is impractical. Confirm it is absent from Release through merged-manifest/resource verification. Never use a broad cleartext exception, trust-all certificate handler, or this HTTP path for credentials/personal data.
- Debug/Release transport behavior is **NOT VERIFIED** until variant processing/build inspection is separately authorized.

No Android cleartext policy was added or changed. iOS ATS and transport configuration were not inspected or modified for this task.

## 7. Release safety findings

### Source-level findings

- **PASS:** diagnostic Settings control, route registration, page display, and request handler are guarded by `kDebugMode`.
- **PASS:** the diagnostic performs no startup request, no background polling, and no configured automatic retry.
- **PASS:** the inspected probe/client path has no custom authorization headers, token forwarding, demo payload, raw-response display, or explicit API logging.
- **PASS:** `main.dart` sets `debugShowCheckedModeBanner: false`.
- **PASS WITH LIMITATIONS:** no `usesCleartextTraffic`, `networkSecurityConfig`, or certificate-validation bypass was found in inspected app source.
- **BLOCKED for production product readiness:** demo data remains in non-debug screens. `LocalDemoData` supplies sample users, rooms, moments, and gifts; `LocalHomeRepository.checkFoundation()` returns a local constant. These paths are not gated by `kDebugMode`, so Release source would still present preview/mock behavior.
- **BLOCKED for production distribution:** Release uses the Debug signing configuration. A dedicated, owner-controlled production signing setup must be prepared separately; no signing material was read.
- **NOT VERIFIED:** whether Release manifest merging adds `INTERNET` or other permissions through dependencies.
- **NOT VERIFIED:** actual Release route/code removal, merged resources, effective cleartext policy, signing result, and artifact contents.

### Artifact-level conclusion

Source guards are a positive signal, not proof of artifact behavior. No Release build, manifest merge, APK/AAB inspection, signing validation, or runtime test was performed. Therefore the Release artifact is **NOT VERIFIED** and must not be described as safe, correctly signed, or free of development-only behavior.

## 8. iOS and iPad limitations

Based on prior Task29/31 source-only findings:

- **BLOCKED / NOT RUN:** this Windows environment has no verified Mac/Xcode build or signing path; iOS/iPadOS compilation and signing have not been verified.
- **PASS WITH LIMITATIONS:** the Xcode project declares iPhone and iPad device families, but this is not runtime or layout proof.
- **NOT VERIFIED:** iOS/iPad physical-device build, signing, native plugin integration, local-network permission behavior, and network connectivity.
- Prior source review found no `NSLocalNetworkUsageDescription` and no explicit ATS exception. Future iOS local-network permission and transport requirements remain separate work.

No iOS configuration was inspected or modified in this task.

## 9. Unknowns and unverified claims

- Effective `minSdk`, `targetSdk`, `compileSdk`, and NDK versions inherited from Flutter.
- Flutter SDK version, dependency/plugin manifest contributions, and resolved Android dependency graph.
- Merged Debug/Profile/Release manifests and effective `INTERNET` permission.
- Effective cleartext policy for each variant and whether dependencies contribute network configuration.
- Release artifact’s route/code retention, resources, signing, and runtime behavior.
- Current physical device/emulator availability and the emulator type’s host networking alias.
- Whether a future selected API address matches a valid local certificate SAN.
- Current Windows Firewall/network/Docker state and whether database/cache ports are contained.
- Runtime behavior of unexpected non-Dio exceptions and Flutter debug logging.
- Whether current or future Release UI is intended to retain demo-preview content.

## 10. Recommended future execution gates

The steps below are recommendations only; none is authorized or completed by this audit.

1. **REQUIRES SEPARATE AUTHORIZATION — resolve Windows/Firewall containment:** follow the Task33 administrator checklist. Confirm legitimate administrative access, inspect existing rules, and establish PostgreSQL/Redis containment. Do not rely on a rule listing alone.
2. **REQUIRES SEPARATE AUTHORIZATION — verify database/cache reachability:** use an approved, safe TCP-only negative test from another device. Until that is done, remote reachability remains **NOT VERIFIED**.
3. **RECOMMENDED — preserve API loopback for an initial local path:** use an emulator-specific host alias only if verified for that emulator, or consider USB reverse forwarding after separate authorization. Do not enable API LAN binding for this first path.
4. **REQUIRES SEPARATE AUTHORIZATION — choose transport:** prefer local HTTPS for physical Wi-Fi testing; otherwise consider only an exact-host Debug-only HTTP policy for liveness after trust/containment gates pass.
5. **REQUIRES SEPARATE AUTHORIZATION — verify variant configuration:** determine effective SDK versions; inspect merged Debug and Release manifests/resources; confirm permission, transport isolation, and diagnostic Release route exclusion.
6. **REQUIRES SEPARATE AUTHORIZATION — prepare Release signing:** replace the Debug signing reference with an approved production signing arrangement before any product Release distribution. Protect signing material and do not place secrets in source control.
7. **REQUIRES SEPARATE AUTHORIZATION — Debug build:** run a Debug build only after all environment, transport, and manifest decisions are approved.
8. **REQUIRES SEPARATE AUTHORIZATION — one-device install:** install only on the approved Android device/emulator after the build gate passes.
9. **REQUIRES SEPARATE AUTHORIZATION — manual liveness request:** tap once and test only `GET /api/liveness`; record sanitized status and avoid secrets or user data.

A successful liveness response proves only API-process reachability. It does not prove database readiness, authentication, messaging, realtime functionality, or voice.

## 11. Operations not performed

- No project source or configuration file was modified; only this requested report was created.
- No Flutter, Gradle, build, manifest-processing, or dependency-resolution command was run.
- No install, emulator, ADB, or Android device operation was performed.
- No HTTP request, network test, or API call was made.
- No API, Docker, PostgreSQL, Redis, or other service was started, stopped, or inspected.
- No Windows, Firewall, UAC, network, or device setting was changed.
- No dependency, plugin, SDK, or tool was downloaded or installed.
- No `.env`, credentials, tokens, secrets, keystore, password, or sensitive environment value was read.
- No Git repository, commit, remote, CI workflow, or upload was created.
- No iOS configuration was modified.

**Final status: PASS WITH LIMITATIONS** for source-level Debug diagnostic design; **BLOCKED** for a controlled physical-device Wi-Fi liveness test and production Release readiness. All merged-manifest, build, artifact, and device claims remain **NOT VERIFIED**. B0 is not complete.
