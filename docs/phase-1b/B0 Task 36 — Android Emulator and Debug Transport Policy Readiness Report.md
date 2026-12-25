# B0 Task 36 — Android Emulator and Debug Transport Policy Readiness Report

**Assessment date:** 2026-12-09
**Mode:** Strictly read-only source and configuration audit
**Executive status:** **BLOCKED** for an emulator or USB liveness test
**Implementation and runtime activity:** **NOT RUN**

## 1. Executive decision

The Android application source does not explicitly permit or deny cleartext HTTP. It relies on Android defaults plus the effective target SDK and merged manifest configuration.

The source facts are:

- The app does not pin `minSdk`, `targetSdk`, or `compileSdk`; all three are inherited from `flutter.*` values in the Flutter Gradle plugin.
- Debug and Profile source manifests declare `android.permission.INTERNET`.
- The Main source manifest does not declare INTERNET and no app-specific Release manifest or flavor is present.
- No `usesCleartextTraffic`, `networkSecurityConfig`, or network-security XML is present in the inspected app source.
- The liveness URL defaults to `http://localhost:3001`.
- A future compile-time `API_BASE_URL=http://10.0.2.2:3001` is possible without changing Dart source.
- The API remains bound to `127.0.0.1` and rejects all wildcard, LAN, localhost alias, and arbitrary host values.

The standard Android Emulator can route `10.0.2.2` to the Windows host while the Windows API stays on loopback. This is technically compatible in theory, but it cannot be authorized as ready because the effective target SDK, merged Debug manifest, and cleartext behavior are unverified.

A narrowly scoped Debug-only HTTP policy is technically feasible as a future implementation, but it must be verified in merged Debug and Release artifacts. It should allow cleartext only for the exact emulator host or USB loopback address and must not be represented by a Main-manifest or global policy. No policy was implemented.

Physical USB reverse forwarding remains a possible alternative for a physical phone, but requires separately authorized ADB/device work and should still use the same loopback-safe API and explicit Debug transport decision.

## 2. Exact files inspected

### Android and Gradle

- `apps/mobile/android/app/build.gradle.kts`
- `apps/mobile/android/settings.gradle.kts`
- `apps/mobile/android/build.gradle.kts`
- `apps/mobile/android/gradle.properties`
- `apps/mobile/android/gradle/wrapper/gradle-wrapper.properties`
- `apps/mobile/android/app/src/main/AndroidManifest.xml`
- `apps/mobile/android/app/src/debug/AndroidManifest.xml`
- `apps/mobile/android/app/src/profile/AndroidManifest.xml`
- `apps/mobile/android/app/src/main/res/values/styles.xml`
- `apps/mobile/android/app/src/main/res/values-night/styles.xml`
- `apps/mobile/android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`

No flavor-specific manifest or network-security XML was found under `apps/mobile/android/app/src`.

### Flutter and API

- `apps/mobile/lib/core/config/app_config.dart`
- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart`
- `apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart`
- `apps/mobile/lib/core/router/app_router.dart`
- `apps/mobile/lib/features/settings/presentation/settings_page.dart`
- `apps/api/src/main.ts`
- `apps/api/src/config/environment.validation.ts`

No `.env`, credential, token, secret, local.properties file, keystore, or password was read.

## 3. Source-configured SDK values and origins

| Value | App source value | Origin/status |
|---|---|---|
| `minSdk` | `flutter.minSdkVersion` | **NOT VERIFIED as a numeric value**; inherited from the resolved Flutter/Flutter Gradle plugin at build time |
| `targetSdk` | `flutter.targetSdkVersion` | **NOT VERIFIED as a numeric value**; inherited from the resolved Flutter/Flutter Gradle plugin |
| `compileSdk` | `flutter.compileSdkVersion` | **NOT VERIFIED as a numeric value**; inherited from the resolved Flutter/Flutter Gradle plugin |
| NDK | `flutter.ndkVersion` | **NOT VERIFIED**; inherited |
| Java source/target compatibility | Java 17 | **PASS** at source level |
| Kotlin JVM target | JVM 17 | **PASS** at source level |
| Android Gradle Plugin | 9.0.1 | **PASS** as a declared plugin version |
| Kotlin Android Plugin | 2.3.20 | **PASS** as a declared plugin version |
| Gradle wrapper | 9.1.0 | **PASS** as a declared wrapper distribution |

The app build file does not hard-code numeric SDK values. Resolving the effective values requires the Flutter tool/Gradle model or an authorized build/manifest-processing task. This audit does not perform that resolution.

## 4. Debug versus Release manifest permission analysis

### Debug

`apps/mobile/android/app/src/debug/AndroidManifest.xml` explicitly declares:

`android.permission.INTERNET`

This source-set manifest should be merged into the Debug variant. The source does not prove the final merged Debug manifest because no Gradle manifest merge was run.

### Profile

`apps/mobile/android/app/src/profile/AndroidManifest.xml` also declares INTERNET. Profile behavior is not required for the proposed liveness test but remains **NOT VERIFIED** at merged-manifest level.

### Main and Release

The Main manifest does not declare INTERNET and contains no app-specific cleartext or network-security setting.

Release permission is **NOT VERIFIED**:

- Main source is the base manifest and would not add INTERNET solely from app source.
- A dependency/plugin manifest could contribute INTERNET or a network policy.
- No dependency resolution or merged Release manifest inspection was authorized.
- `GeneratedPluginRegistrant.java` shows plugin registration source but does not establish the resolved plugin manifest graph.

No app-specific Release manifest or flavor-specific manifest was found.

### Manifest placeholders

The Main manifest uses `${applicationName}`, which is the normal Flutter application-class placeholder supplied by the Flutter/Android build configuration. No network-related manifest placeholder was found.

`app/build.gradle.kts` contains no `manifestPlaceholders` entry for network configuration or cleartext behavior. Gradle has no flavor to add a variant-specific placeholder.

Dependency-contributed manifest placeholders or manifest entries remain **NOT VERIFIED** without dependency resolution and merged-manifest output.

## 5. Cleartext and network security policy analysis

### Source-configured transport behavior

The current API URL is HTTP: `http://localhost:3001`.

The inspected source:

- does not set `android:usesCleartextTraffic`;
- does not reference `android:networkSecurityConfig`;
- contains no network-security XML resource;
- does not use `manifestPlaceholders` for a network policy;
- adds no app-level certificate-trust or Dio TLS-bypass configuration.

Thus, cleartext HTTP is left to Android’s effective platform defaults and variant configuration.

### Android SDK effect

The effective target SDK is unknown. If the resolved target is Android 9/API 28 or newer, Android defaults generally deny cleartext HTTP unless the effective policy permits it. This is a platform behavior conclusion, not a result from a build or device test.

If the resolved target is lower, platform behavior may differ, but the target was not determined. No numeric value should be assumed.

### Existing policy

No existing network security configuration is present in the app source. Therefore:

- cleartext is not explicitly permitted;
- cleartext is not explicitly denied by app source;
- effective permit/deny status is **NOT VERIFIED**;
- no Release cleartext exception is currently visible in source;
- no source evidence proves the absence of a dependency-added cleartext policy.

## 6. Safest proposed Debug-only transport policy

### Preferred implementation direction

The safest future implementation is to keep the API and test path loopback-only and use a Debug source-set resource with the exact host allowed.

A future implementation could add a network-security configuration resource only under `android/app/src/debug/res/xml/`, reference it only from `src/debug/AndroidManifest.xml`, and allow cleartext only for:

- `10.0.2.2` for the standard Android Emulator, or
- `127.0.0.1` for an ADB reverse-forwarded physical device.

Those hosts must be separate alternatives. The implementation should not allow both broadly or allow a wildcard/CIDR/domain list.

The policy should be associated only with the Debug manifest. The Main and Profile manifests should remain unchanged. Release must not merge or inherit this resource/reference.

The implementation would still require:

- `API_BASE_URL` set correctly for the chosen transport;
- API startup while the listener remains `127.0.0.1`;
- an authorized Debug build;
- an authorized merged-manifest check;
- a manual liveness request only.

This design would not disable Network Security globally, add `usesCleartextTraffic=true` to Main or Release, trust all certificates, disable certificate validation, or allow arbitrary destinations.

### USB implementation note

For USB reverse forwarding, the app’s loopback URL should be `http://127.0.0.1:3001` or the equivalent `http://localhost:3001`, paired with `adb reverse tcp:3001 tcp:3001` in a future separately authorized task. The API remains on Windows `127.0.0.1`.

No ADB command or reverse mapping was performed.

### Emulator implementation note

For the standard Android Emulator, `10.0.2.2` is the host alias and not the PC’s Wi-Fi address. If it is the selected Debug host, the policy should be scoped to that exact emulator host. This is not applicable to every emulator implementation.

### HTTPS alternative

Local HTTPS remains preferable for any future physical-device Wi-Fi path. It requires a valid local certificate/SAN and normal Android trust; no trust-all handler or disabled validation is permissible. It is not required for the loopback emulator/USB scope if an exact Debug-only HTTP policy is separately approved.

## 7. Emulator versus USB recommendation

### Emulator: recommended first path, conditional

The standard Android Emulator is the safer earliest test path because it can avoid Wi-Fi exposure and keep the API at `127.0.0.1`.

Recommended conditions:

- confirm that the emulator type supports `10.0.2.2`;
- confirm Debug merged manifest permission and cleartext policy;
- authorize a Debug build and API startup;
- use `http://10.0.2.2:3001`;
- test only `GET /api/liveness`.

Emulator availability and host-routing behavior are **UNKNOWN**.

### USB reverse: alternative for a physical phone

USB reverse forwarding can route device-loopback port 3001 to the host loopback API. It does not expose the API to Wi-Fi or require an API LAN bind.

Recommended conditions:

- authorize ADB and USB-debug device pairing;
- confirm the reverse mapping and its teardown;
- confirm Debug/Release manifest transport isolation;
- keep the API listener at `127.0.0.1`;
- test only the liveness endpoint.

USB/ADB availability and actual mapping behavior are **NOT VERIFIED**.

### Why Wi-Fi is not the fallback

Physical Wi-Fi testing is blocked until database/cache containment, trusted-network confirmation, API-only LAN opt-in, and Android transport-policy verification are all complete. The current API host validator rejects a LAN address, so the mobile URL alone cannot enable Wi-Fi access.

## 8. Remaining unknowns and verification requirements

Before an authorized test:

1. Resolve numeric effective `minSdk`, `targetSdk`, and `compileSdk` values using the Flutter/Gradle toolchain.
2. Inspect effective Debug, Profile, and Release merged manifests.
3. Confirm Debug INTERNET permission is present in the merged Debug manifest.
4. Determine whether Release/Main receives INTERNET through app or dependency manifests.
5. Confirm effective target SDK and Android cleartext default.
6. Confirm no dependency manifest introduces `usesCleartextTraffic` or a broad network-security policy.
7. If Debug HTTP is selected, approve an exact-host Debug-only network-security resource and verify no Main/Release merge inherits it.
8. Confirm the exact emulator type and host alias, or confirm a separate approved USB reverse mapping.
9. Separately authorize and verify API startup with `API_HOST=127.0.0.1` and the approved API port.
10. Perform an authorized Debug build and artifact/manifest inspection; build success is not currently established.
11. Separately authorize emulator launch or device install/test.
12. Verify that the liveness screen sends only manual `GET /api/liveness` and shows no raw data or credentials.

Network and database/cache containment remain outside this source-only audit. No negative reachability test was performed.

## 9. Operations explicitly not performed

- No source or configuration file was modified.
- No Gradle, Flutter, or Android build or manifest merge was run.
- No dependency, SDK, tool, or plugin was downloaded or installed.
- No emulator was launched or inspected.
- No ADB command, USB pairing, or reverse forwarding was performed.
- No API, Docker, PostgreSQL, Redis, or other service was started or stopped.
- No network request, listener check, network scan, or connectivity test was made.
- No Firewall, UAC, Windows, router, network-profile, or device setting was changed.
- No `.env`, credential, token, secret, keystore, or password was read.
- No Git repository, commit, remote, CI workflow, or upload was created.
- No PC restart occurred.

**Final status:** **PASS WITH LIMITATIONS** for source-level compatibility; **BLOCKED** for any emulator or USB test authorization. Effective SDK and merged-manifest values remain **NOT VERIFIED**. No emulator, device, API, or network connection has been tested. B0 is not complete.
