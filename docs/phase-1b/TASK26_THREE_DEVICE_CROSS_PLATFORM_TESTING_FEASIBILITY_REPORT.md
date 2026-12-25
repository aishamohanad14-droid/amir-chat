# Task26 — Three-Device Cross-Platform Testing Feasibility

**Assessment date:** 2026-12-09  
**Project:** AMIR CHAT  
**Mode:** Read-only assessment  
**Overall decision:** **BLOCKED** for the proposed three-device API test  
**Application builds/device installs/tests:** **NOT RUN**

## 1. Executive decision

The desired architecture is technically feasible without paid hosting: a Windows computer can host a private development API, while Android and iOS devices on the same trusted Wi-Fi connect to the computer’s private LAN address. However, **the current setup is not safe or ready to test that architecture**:

1. A read-only Docker status check found PostgreSQL and Redis containers running and healthy, but their host ports are published on `0.0.0.0` and `[::]`. That does not satisfy the requirement that only the API be reachable from devices. Actual reachability also depends on Windows Firewall/Wi-Fi controls and was **NOT VERIFIED**. Do not expose or use these data-service ports from the phones.
2. No API listener was observed on port 3001. The API is not currently running.
3. Flutter has a compile-time `API_BASE_URL`, but it defaults to `localhost`, and the Dio client is not used by the app. No mobile screen calls the API.
4. The Android project and local Android toolchain are present, so a debug APK is **theoretically possible** on this Windows computer. No build was run, and SDK licenses/dependency-cache readiness were not verified.
5. The iOS project targets both iPhone and iPad, but iOS build/sign/install requires macOS and Xcode. There is no Mac in the owner’s current environment, and the iOS `Podfile` is missing despite native Flutter plugins.
6. The current mobile app is an interactive **local preview**. Registration, login, sessions, persisted profiles, messaging, realtime updates, and device-to-device interaction are not implemented.

**Answers to the required decision questions**

| Question | Finding |
|---|---|
| Can the Android phone be tested from this Windows machine? | **PARTIAL.** UI/debug testing is plausible: Flutter 3.44.6/Dart 3.12.2, JDK 17, Android SDK folders, and SDK `adb.exe` are present. Build/install was **NOT RUN**; a device was not verified. API testing additionally requires safe port isolation, HTTP/TLS configuration, and actual app API calls. |
| Can the iPhone be tested without owning a Mac? | **NOT DIRECTLY.** A cloud macOS builder is a possible alternative, but requires source transfer and signing; the free Personal Team route is not verified on the selected cloud builder. |
| Can the iPad be tested without owning a Mac? | **NOT DIRECTLY.** Same iOS build/signing limitation as iPhone. The Xcode target includes iPad. |
| Can all three devices communicate with a local API without paid hosting? | **Technically yes, once implemented and secured.** No public hosting is necessary. Current app/API and network exposure are blockers. |
| Minimum safe next implementation step? | Separately authorize safe isolation of the existing PostgreSQL/Redis host ports while preserving protected resources, then implement a debug-only API health probe/configuration and test it first on one Android device. |
| What must exist before real messaging tests? | Auth/session foundations, persisted user/message models and endpoints, authorization, a realtime server/client flow, reconnect/error handling, and working signed installs on the target devices. |

## 2. Read-only evidence snapshot

The following checks were read-only; no service, container, device, build, or test action was performed:

- Flutter SDK metadata file reports stable Flutter **3.44.6** and Dart **3.12.2**. The project requires Dart `^3.12.2` in [pubspec.yaml](../../apps/mobile/pubspec.yaml).
- `flutter`, `dart`, `java`, and Docker executables are found on PATH. The Java executable is under a JDK 17 installation.
- The Android SDK path configured in `android/local.properties` exists; platform-tools, SDK platforms, and build-tools folders exist. `adb.exe` exists under that SDK, but `adb` is **not** on PATH. Installed folders include Android platforms 34, 35, 36, and 36.1 and build tools 34.0.0 through 37.0.0. SDK license acceptance, actual selected Gradle/SDK compatibility, and dependency cache readiness were not tested.
- The iOS project has an Xcode project/workspace, but neither `ios/Podfile` nor `ios/Podfile.lock` exists.
- Read-only `docker ps` showed:
  - `amir-chat-phase2-test-postgres-1`: running, healthy; no published host port shown.
  - `amir-chat-postgres-1`: running, healthy; host port 5432 published on `0.0.0.0` and `[::]`.
  - `amir-chat-redis-1`: running, healthy; host port 6379 published on `0.0.0.0` and `[::]`.
- A read-only listener check found no listener on API port 3001. It found listeners on 5432 and 6379. No application request, database connection, or Redis command was made.
- No device was installed, paired, or enumerated. No current iPhone/iPad build or network reachability was verified.

## 3. Android feasibility

### Project configuration

- Android is configured as a Flutter target. Relevant files: [Android app Gradle config](../../apps/mobile/android/app/build.gradle.kts), [Android main manifest](../../apps/mobile/android/app/src/main/AndroidManifest.xml), and [Android debug manifest](../../apps/mobile/android/app/src/debug/AndroidManifest.xml).
- Android package/application ID and Gradle namespace: `com.amirchat.mobile`.
- Flutter app version in [pubspec.yaml](../../apps/mobile/pubspec.yaml): `1.0.0+1`.
- The Android Gradle configuration uses Flutter-provided `compileSdk`, `minSdk`, `targetSdk`, and NDK versions; the app does not pin these values directly. The root Android Gradle plugin is `9.0.1`, Kotlin plugin `2.3.20`, and Gradle wrapper `9.1.0`.
- Debug builds receive the Android `INTERNET` permission from `src/debug/AndroidManifest.xml`. The main manifest does not declare it itself; the final merged release manifest was not inspected.
- No app-level `usesCleartextTraffic` or custom network-security configuration is present in the inspected manifests. Flutter’s effective `targetSdk` comes from the installed Flutter SDK. For Android targets 28 and later, cleartext HTTP is denied by default unless an applicable network-security configuration allows it. Therefore, a debug URL using `http://<LAN-IP>` may fail unless the debug-only policy explicitly permits it or the test API uses trusted HTTPS.

### Build/install feasibility

**Status: PARTIAL — theoretically feasible; NOT RUN.**

The local Flutter/Dart versions match the declared Dart lower bound, a JDK 17 installation is present, the Android SDK and `adb.exe` exist, and a Gradle wrapper is included. This is enough to say a Windows debug APK is plausible, not enough to claim it will build successfully. SDK license state, Android Gradle/Flutter compatibility at build time, cached packages, device driver/USB authorization, available memory, and actual device enumeration remain **NOT VERIFIED**.

The project’s [Gradle properties](../../apps/mobile/android/gradle.properties) set a maximum Gradle heap of `-Xmx8G`. This is a maximum, not a preallocation, but it may cause memory pressure on a constrained host. No current RAM measurement was taken for this task; do not start a build until the owner authorizes it and current capacity is reviewed.

For iterative development, a USB-connected Android device with USB debugging authorized is usually simplest: `flutter run -d <device-id>` builds and installs the debug app and supports logs/hot reload. A one-time debug APK can instead be transferred manually, but that is less convenient for logs and updates. `adb.exe` is present inside the SDK but not on PATH. No ADB install command was run.

## 4. iPhone feasibility

### iOS target and build requirements

- An iOS Runner project exists: [iOS Xcode project](../../apps/mobile/ios/Runner.xcodeproj/project.pbxproj), [Info.plist](../../apps/mobile/ios/Runner/Info.plist), and [AppDelegate.swift](../../apps/mobile/ios/Runner/AppDelegate.swift).
- The Xcode build settings set `TARGETED_DEVICE_FAMILY = "1,2"` and `IPHONEOS_DEPLOYMENT_TARGET = 13.0`; `1,2` includes iPhone and iPad.
- Flutter’s official iOS setup requires Xcode/macOS to build and run on physical iOS devices. Device trust, Developer Mode, signing, and CocoaPods/plugin setup are also required. Windows cannot run Xcode or produce/install the normal iOS app from this checkout.
- The repo currently has no `ios/Podfile` or `Podfile.lock`. Flutter documents CocoaPods as required for plugins that contain native iOS/macOS code. `livekit_client` is a declared Flutter dependency; its native iOS integration cannot be assumed ready without a Mac-side CocoaPods/Xcode validation.
- `Info.plist` does not contain `NSAppTransportSecurity` or `NSLocalNetworkUsageDescription`. App Transport Security normally expects HTTPS; local-network privacy may prompt for permission when the app accesses LAN services. Exact behavior must be validated on the target iOS version after adding an appropriate purpose string and safe local-network configuration.

### Free Apple account / cloud builder

- Apple’s current developer-account documentation says a free Personal Team can install and test apps on the owner’s devices **using Xcode on a Mac**. Personal Team provisioning is temporary: up to 10 App IDs and 3 devices; profiles/apps need re-provisioning after 7 days; up to 3 installed apps per device. This is suitable only for limited personal testing, not TestFlight distribution.
- Apple’s Developer Program is currently listed at **US$99/year** and includes TestFlight. No Apple account was created and no membership decision was made.
- A cloud macOS CI service could build the iOS target instead of an owner-owned Mac. Codemagic’s official pricing currently lists an individual plan with 500 free Mac mini M2 build minutes/month, one parallel build, a 120-minute build duration limit, and 30-day build history/artifact storage; further M2 minutes are listed at $0.095/minute. Taxes and policy changes may apply.
- Codemagic’s iOS signing guide says iOS signing through its service requires Apple Developer Program membership and uses signing certificates/provisioning profiles or App Store Connect API credentials. Therefore, a free builder minute allowance does **not** establish a free signed install route. The cloud service also needs access to source code and signing material. Using it would require explicit approval for private-source transfer, vendor processing, credentials, signing, and any paid membership. None occurred.
- GitHub Actions is another possible macOS runner route, but the project folder is not currently a Git repository. It would require a separately approved private repository/source transfer and a workflow; private-runner usage draws from account included compute and can be billed when exhausted. Public source publication is not an acceptable default.

**Conclusion for iPhone:** **BLOCKED locally on Windows; POTENTIALLY POSSIBLE through an approved cloud macOS build/signing route, but NOT VERIFIED.** A free Apple Personal Team alone does not remove the need for Mac/Xcode.

## 5. iPad feasibility

The iOS Xcode target supports iPad (`TARGETED_DEVICE_FAMILY = "1,2"`), and [Info.plist](../../apps/mobile/ios/Runner/Info.plist) declares separate iPad orientation support. The same iOS target can therefore produce an iPhone/iPad-capable app once iOS build and signing prerequisites are satisfied.

**Responsive suitability: PARTIAL / NOT VERIFIED.** The app uses scrollable Flutter layouts, and [room_detail_page.dart](../../apps/mobile/lib/features/rooms/presentation/room_detail_page.dart) constrains that screen to a maximum width of 620 logical pixels. However:

- There is no general `LayoutBuilder`, adaptive navigation, or tablet-specific layout strategy in the inspected app.
- [app_shell.dart](../../apps/mobile/lib/shared/widgets/app_shell.dart) keeps bottom navigation for all widths.
- Existing widget tests check narrow phone sizes (320 px) but contain no tablet/iPad layout tests in [widget_test.dart](../../apps/mobile/test/widget_test.dart).
- No iPad rendering or orientation test was run.

The app may render on iPad, but that is not proof of an intentional or polished tablet layout.

## 6. Windows/macOS build limitations

| Target/action | Current feasibility |
|---|---|
| Android debug build on Windows | **PARTIAL** — local Flutter, Dart, JDK, SDK folders, and Gradle wrapper are present; build and license state **NOT VERIFIED**, **NOT RUN**. |
| Android USB install from Windows | **PARTIAL** — SDK `adb.exe` exists but is not on PATH; no phone enumeration/authorization was performed. |
| iOS build/sign/install on this Windows machine | **BLOCKED** — Xcode and Apple device signing workflow require macOS. |
| iOS build/sign/install on borrowed/owned Mac | **POTENTIALLY POSSIBLE** — requires Xcode, CocoaPods, iOS platform support, Apple ID/Personal Team or paid membership, device trust/Developer Mode, and the missing Podfile/plugin validation. |
| iOS build through cloud macOS service | **POTENTIALLY POSSIBLE** — code/signing transfer and provider account approval required; costs/limits apply; not tested. |
| Build any package in this assessment | **NOT RUN**, as required. |

## 7. Local Wi-Fi architecture

### Proposed flow

`Android + iPhone + iPad → trusted Wi-Fi → Windows private LAN IP → API TCP 3001`

This requires no public hosting subscription, router port forwarding, public IP, or public tunnel. All devices must be on the same non-guest Wi-Fi/subnet, and access-point client isolation must not block device-to-computer traffic.

### API addressing and binding

- [AppConfig](../../apps/mobile/lib/core/config/app_config.dart) supports compile-time `API_BASE_URL`, but defaults to `http://localhost:3001`. On a physical phone, `localhost` means that phone, not the Windows computer.
- [dio_client.dart](../../apps/mobile/lib/core/data/dio_client.dart) creates a Dio client using this value and 15/30-second timeouts. Search of the mobile app found no call to `createApiClient()`, no Socket.IO client initialization, and no UI/API health request. Setting the define alone will not make the app communicate with the server.
- [API main.ts](../../apps/api/src/main.ts) reads `API_PORT` (default 3001) and calls `app.listen(port)` without an explicit host. No `API_HOST` setting exists. Node’s server default binds an unspecified address (commonly `::`/`0.0.0.0`), so treat it as potentially reachable on all host interfaces until binding and Windows Firewall behavior are deliberately configured and verified.
- The API exposes only `GET /api`, `GET /api/health`, `GET /api/liveness`, and `GET /api/readiness` from [app.controller.ts](../../apps/api/src/app.controller.ts). The global `/api` prefix is set in `main.ts`. Readiness checks PostgreSQL and Redis; liveness does not.
- The API port 3001 was not listening during the read-only snapshot. A future local API process should be the only service permitted from the Wi-Fi subnet.

### Database/Redis exposure — blocking finding

**Status: FAIL for current LAN isolation; firewall reachability NOT VERIFIED.**

The local [Compose configuration](../../infrastructure/docker/compose.yaml) publishes PostgreSQL 5432 and Redis 6379 using host-port mappings without a loopback-only host address. The running Docker status check confirms these two ports are currently published on `0.0.0.0` and `[::]`. This creates host-wide bindings that may be reachable from the LAN unless Windows Firewall or Wi-Fi isolation blocks them. Do not rely on an assumed firewall state.

The current containers are available/healthy, but the current published-port configuration is **not suitable as-is** for the proposed phone test. The phase2 test Postgres container has no published host port in the status output. No Docker resource was changed. A separately authorized future task must restrict database/Redis reachability (for example, loopback-only host bindings or a verified firewall policy) while preserving the protected containers and volumes. Do not run Compose lifecycle commands to apply changes without owner authorization.

### Firewall, TLS, and email testing

- If Windows Firewall blocks inbound access, a narrowly scoped **Private-profile** rule for API TCP 3001 from the trusted local subnet may be needed. Do not allow all profiles, all remote addresses, or ports 5432/6379. The current network profile and firewall reachability were not checked or changed.
- The API can serve a LAN test only after its listener address/port and firewall scope are verified. No router port forwarding/public tunnel is needed or permitted.
- For a health-only smoke test on isolated trusted Wi-Fi, a narrowly debug-only HTTP exception could be considered, but it is not configured. For credentials/messages or any realistic user data, require HTTPS/WSS with a certificate trusted by all devices; do not disable certificate validation or use a broad “allow all HTTP” exception. Android debug manifest grants Internet permission but has no cleartext opt-in; iOS Info.plist has no ATS/local-network purpose configuration.
- Flutter native HTTP calls are not governed by browser CORS, but web clients still are. Use the existing exact-origin CORS policy if web testing is later included.
- Email verification is not implemented. When it is, use a local-only email sink (for example, a test SMTP inbox bound to loopback) rather than real email during device tests. A verification link opened on a phone must resolve to an approved LAN URL; no local email sink currently exists.

## 8. Current application functionality audit

Classification is based on source and existing test **definitions**, not test execution. `NOT RUN` means no runtime/test evidence was produced in this task.

| Capability | Classification | Status / evidence |
|---|---|---|
| App startup | Implemented as a Flutter `MaterialApp.router` with Riverpod and localization. Existing widget tests describe startup/navigation behavior. | **PARTIAL** — code/test source exists; `flutter test` and physical-device startup **NOT RUN**. |
| Registration | Not implemented. No signup screen/API route or service call. | **BLOCKED** — [auth controller](../../apps/api/src/auth/auth.controller.ts) and [auth service](../../apps/api/src/auth/auth.service.ts) are empty; app router has no auth routes. |
| Login | Not implemented. | **BLOCKED** — no login handler, auth UI, or API call. |
| Session handling | Not implemented. | **BLOCKED** — no token/session storage, refresh, revocation, or reuse handling found. |
| User profiles | UI-only preview. Profile screen reads a fixed local demo user and static counters. | **PARTIAL** — no profile API or persistence; [profiles controller/service](../../apps/api/src/profiles/profiles.controller.ts) and `profiles.service.ts` are placeholders. |
| User-to-user messaging | Not implemented. No conversation/chat screen or send/read flow. | **BLOCKED** — [messaging controller](../../apps/api/src/messaging/messaging.controller.ts) and [messaging service](../../apps/api/src/messaging/messaging.service.ts) are empty. |
| Message persistence | Not implemented. | **BLOCKED** — current Prisma schema does not include messages/conversations; no messaging repository/API. |
| Real-time updates | Not implemented. | **BLOCKED** — `socket_io_client` exists in [pubspec.yaml](../../apps/mobile/pubspec.yaml), but no mobile socket initialization or server WebSocket gateway was found. |
| Device-to-device interaction | Not implemented. | **BLOCKED** — no shared server-backed user/message state exists. |
| Room/follow/like/gift/wallet UI actions | Primarily UI-only/local preview state. `LocalDemoData` supplies fixed users/rooms/moments; room seat selection, follows, and likes are local in-memory state. | **PARTIAL** — interactive preview only; not server-backed and not financial/voice functionality. |
| API client | Dio helper and configurable base URL exist. | **PARTIAL** — helper is unused by app features; no endpoint behavior/error UI. |
| Error handling | API has global exception filter/health behavior; Dio sets connection/receive timeouts. | **PARTIAL** — no user-facing network error states, retry policy, or request diagnostics were found. |
| Network reconnection | Not implemented. | **BLOCKED** — no API request flow or Socket.IO reconnect handling exists. |
| iPhone/iPad layout | Scrollable UI and one constrained room-detail layout exist; no general responsive/tablet strategy. | **PARTIAL / NOT VERIFIED** — no iPad device test or tablet widget test. |
| Android/iOS differences | Flutter project contains both native runner structures. | **PARTIAL** — debug HTTP/ATS/local-network permission behavior and plugin integration are not verified; no builds/devices run. |

The existing mobile widget test source checks local navigation, search/filter, local preview reactions, language direction, wallet/gift preview messages, and small phone widths. It does **not** establish registration, login, network, messaging, reconnection, or iPad behavior. No tests were executed in this assessment.

## 9. Proposed three-device test matrix

All rows below are future scenarios only; **NOT RUN**.

| # | Scenario / devices | Current status | Future pass condition / blocker |
|---:|---|---|---|
| 1 | Launch preview app on Android, iPhone, and iPad | **BLOCKED** on iOS build/signing; Android build/device install **NOT RUN** | Install the same approved app version on all three devices; verify startup, language, orientation, and no crash. |
| 2 | Connect all devices to one local API | **BLOCKED** | Add a real API client/diagnostic flow, set `API_BASE_URL` to the Windows private LAN address, secure DB/Redis ports, bind/firewall only the API, and confirm the same server identity from each device. |
| 3 | Check API health | **PARTIAL** | API currently defines health/liveness/readiness but is not running. A future in-app diagnostic should call `/api/health`; acceptance is a valid response from all devices, not merely a local browser response. |
| 4 | Compare phone/tablet layout and rotation | **PARTIAL** | Current source supports iPad target but lacks tablet testing. Check navigation, text wrapping, dialogs, scroll, portrait/landscape, RTL/LTR; record overflow and unreachable controls. |
| 5 | Registration/login on each device | **BLOCKED** | Do not test until auth, password policy, email verification, session/token lifecycle, and error states are implemented and backed by real API/database flows. |
| 6 | Device A sends message; devices B/C receive and reload history | **BLOCKED** | Requires authorized messaging endpoints, database persistence, authorization, realtime gateway/client, and offline history; none exists. |
| 7 | Disconnect/reconnect Wi-Fi or API, resume app | **BLOCKED** for product behavior | Requires explicit timeout, reconnect/backoff, duplicate/ack handling, resync, and session behavior; currently no network/realtime client path. |
| 8 | Record device-specific failures | **PARTIAL** | For future runs record app/build version, OS version, device model, orientation/locale, timestamp, API response status, and sanitized logs; never record tokens, passwords, or full secret-bearing headers. No issue was collected now. |

Use synthetic accounts/content only. Do not invite testers or use real personal data before separate owner approval and security gates.

## 10. Free testing options and limitations

| Route | Cost/requirements | Limitations |
|---|---|---|
| Android from current Windows PC | No hosting cost. Flutter/JDK/Android SDK appear locally installed. | Build/device connection not verified; `adb` is not on PATH; Android cleartext policy may block local HTTP. |
| iPhone/iPad with free Apple Personal Team | $0 Apple account; requires Mac + Xcode and physical-device signing/setup. | Profiles/apps expire after 7 days, max 3 registered devices and 3 installed apps/device; no TestFlight. This owner has no Mac. |
| Codemagic cloud macOS | Free individual allowance currently lists 500 Mac mini M2 minutes/month; overage currently $0.095/minute; one parallel build. | Requires source in the service/connected repo and code-signing setup. Codemagic docs say iOS signing requires Apple Developer Program membership. Artifacts expire after 30 days; limit 120 minutes/build. |
| GitHub Actions macOS | Private-repository workflows may use included compute usage; additional usage is billable per account/runner. | The current workspace is not a Git repository and has no CI workflow. Requires private source upload/repository, account setup, secure signing secrets, and billing review. Public repository/source publication is not recommended. |
| Local API on trusted Wi-Fi | No hosting subscription; Windows computer remains the server. | Requires API feature work, firewall/bind configuration, and DB/Redis isolation. The current DB/Redis mappings violate the intended LAN boundary. Wi-Fi client isolation may prevent access. |

No build service or Apple account was connected. No source was uploaded or transferred.

## 11. Required prerequisites

Before any authorized device test:

1. **Network containment:** separately approve and establish that PostgreSQL 5432 and Redis 6379 are not reachable from Wi-Fi, without losing or altering protected container data. Verify the approved bindings/firewall rather than assuming it.
2. **API listener:** decide on a LAN-only binding strategy. Add/confirm host configuration (none exists currently) and a private-profile firewall rule limited to the API port and trusted subnet. Verify no public interface/router forwarding.
3. **Mobile API probe:** wire the existing `API_BASE_URL` and Dio helper into a small debug-only health check; include visible success/failure and timeout status. Avoid tokens/credentials in diagnostics.
4. **Transport policy:** use a trusted HTTPS certificate for meaningful account/message tests. If an HTTP exception is used solely for debug health testing, scope it to debug builds and the local test endpoint, then remove it before release.
5. **Android:** confirm `flutter doctor -v`, SDK license readiness, Gradle/SDK compatibility, the merged manifest permission/network policy, and a USB-debug-authorized device; review host memory first because Gradle has an 8 GB maximum heap setting.
6. **iOS/iPad:** obtain an authorized Mac or approved cloud macOS route; restore/validate the missing Podfile and native plugin integration; establish Apple signing, trust, and Developer Mode. Add the needed local-network usage explanation and transport policy; verify both devices and orientations.
7. **Backend:** verify API startup and `/api/liveness`; for `/api/health`, ensure both dependencies are healthy. Do not run migrations/tests/Compose operations without their separate authorization.
8. **Functionality:** implement auth, profiles, messaging persistence, realtime transport, authorization, error/reconnect handling, and automated coverage before attempting multi-device conversations.
9. **Test policy:** use synthetic accounts, a written issue log, no tester invitations, and explicit owner approval for every build/distribution or system/network change.

## 12. Recommended next task

The next task should be a separately authorized **local LAN smoke-test readiness task**, not a three-device messaging test:

1. First address the current `0.0.0.0` / `[::]` PostgreSQL and Redis port publications. Because those containers are protected and running, any binding/firewall remediation must be explicitly approved and must preserve container data/identity boundaries. Do not run Compose lifecycle commands as part of this assessment.
2. Add a configurable API host/port strategy and a narrowly scoped API-only LAN access policy.
3. Add a debug health-check flow using the existing compile-time API base URL; test the API from one Android phone first.
4. Separately arrange Mac/Xcode or an approved cloud macOS builder for the iPhone/iPad preview install. Validate tablet layout before expanding to backend scenarios.

Only after these gates pass should a new task propose registration, login, or cross-device messaging implementation/testing.

## 13. Exact commands for a later separately authorized task

The commands below are **not executed now**. Placeholders must be replaced only after the owner verifies the private LAN IP, device IDs, and safe network policy. Do not put credentials in command history. Do not run database/Redis ports from a phone.

### Windows tool/device readiness

```powershell
Set-Location 'C:\Users\HP\Desktop\amir\amir-chat\apps\mobile'
flutter doctor -v
flutter devices
```

These are future checks; the current assessment did not run Flutter commands.

### API on Windows (only after the LAN port-isolation prerequisite)

```powershell
Set-Location 'C:\Users\HP\Desktop\amir\amir-chat'
pnpm --filter api start:dev
```

This existing command starts the API with its current default binding behavior. **Do not use it for Wi-Fi access until the API host/firewall is deliberately scoped and PostgreSQL/Redis ports are no longer LAN-accessible.** API dependencies must already be configured using approved local settings; this report does not provide or repeat credentials.

Local-only health checks after an authorized start:

```powershell
Invoke-RestMethod -Uri 'http://127.0.0.1:3001/api/liveness'
Invoke-RestMethod -Uri 'http://127.0.0.1:3001/api/health'
```

The second endpoint checks dependencies. A device-side test should use the in-app health probe; opening a URL in a browser alone does not prove Flutter API integration.

### Android debug run/build (after network and app-probe work)

```powershell
Set-Location 'C:\Users\HP\Desktop\amir\amir-chat\apps\mobile'
flutter run -d <ANDROID_DEVICE_ID> --dart-define="API_BASE_URL=https://<WINDOWS_PRIVATE_LAN_HOST>:<TLS_PROXY_PORT>"
```

If a standalone debug APK is explicitly needed:

```powershell
flutter build apk --debug --dart-define="API_BASE_URL=https://<WINDOWS_PRIVATE_LAN_HOST>:<TLS_PROXY_PORT>"
```

The API currently serves plain HTTP; it has no TLS listener. The HTTPS example requires an approved local TLS terminator on that address/port, forwarding privately to the API. For a health-only debug smoke test, HTTP could be used only after a narrowly scoped debug cleartext exception is added on Android/iOS; do not send credentials or messages over that route. `API_BASE_URL` is currently configurable, but the app does not call the Dio client, so these commands alone do not prove API communication. The app health flow and transport policy must be implemented first.

### iPhone/iPad (run on an approved Mac or supported cloud Mac)

```bash
cd /path/to/amir-chat/apps/mobile
flutter doctor -v
flutter devices
flutter run -d <IPHONE_OR_IPAD_DEVICE_ID> --dart-define=API_BASE_URL=https://<WINDOWS_PRIVATE_LAN_HOST>:<TLS_PROXY_PORT>
```

Requires Xcode, CocoaPods/iOS plugin setup, signing, device trust/Developer Mode, source availability on that Mac, and an approved local TLS endpoint. This command is not usable from Windows and is not authorized by Task26.

### Read-only status checks (not a substitute for remediation)

```powershell
Get-NetTCPConnection -State Listen |
  Where-Object { $_.LocalPort -in @(3001, 5432, 6379) } |
  Select-Object LocalAddress, LocalPort

docker ps --format '{{.Names}}|{{.Ports}}|{{.Status}}'
```

These commands only inspect listeners/containers. No `docker compose up/down`, Docker lifecycle, database command, migration, test, or firewall command is recommended for the current protected-resource state.

## 14. Official references consulted

Public documentation retrieved on 2026-12-09; recheck current requirements and prices before a future implementation task.

- [Flutter iOS setup and physical-device testing](https://docs.flutter.dev/platform-integration/ios/setup)
- [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup)
- [Apple developer account overview and Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account)
- [Apple Developer Program pricing and TestFlight](https://developer.apple.com/programs/)
- [Codemagic pricing](https://codemagic.io/pricing/)
- [Codemagic iOS code signing requirements](https://docs.codemagic.io/yaml-code-signing/signing-ios/)
- [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
- [GitHub-hosted runner selection](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job)
- [Android network security configuration and cleartext policy](https://developer.android.com/privacy-and-security/security-config)
- [Apple App Transport Security](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity)
- [Apple local network privacy technical note](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- [Node.js `server.listen()`](https://nodejs.org/api/net.html#serverlistenport-host-backlog-callback)

## 15. Actions not performed

**PASS — read-only boundary observed.** Source/configuration and local tool metadata were inspected. Docker was queried only with read-only `docker ps`; local listening ports were inspected read-only. No application was built or installed; no Flutter build/test, ADB install/device modification, database/Redis connection, SQL, migration, Docker lifecycle, software/tool installation, account creation, source upload, repository/CI creation, firewall/network change, or tester invitation occurred. No `.env` file or signing key/token value is included in this report. All existing Docker resources were left unchanged.

**Final status: BLOCKED for the three-device test; Android UI testing is PARTIAL, and iPhone/iPad testing is BLOCKED locally on Windows.**
