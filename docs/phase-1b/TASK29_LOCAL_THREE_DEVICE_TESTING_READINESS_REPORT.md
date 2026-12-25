# B0 Task 29 — Local Three-Device Testing Readiness Report

**Assessment date:** 2026-12-09  
**Mode:** Strictly read-only source/configuration audit  
**Overall status:** **BLOCKED** for end-to-end three-device testing  
**Builds, service starts, network changes, and device tests:** **NOT RUN**

## Executive decision

The project has Flutter targets configured for Android, iPhone, and iPad, and the UI can run as a local preview. It is **not ready for device-to-API testing**:

- The mobile app uses local demo data. Although a configurable `API_BASE_URL` and Dio helper exist, no app feature calls the helper and there is no connection-status screen or health request.
- The NestJS API has working health/liveness/readiness code in source, but no authentication, user, room, messaging, or other business endpoint handlers are implemented. The auth and messaging controllers/services are empty; no server WebSocket gateway was found.
- The API has no explicit host-binding setting and calls `app.listen(port)` without a hostname. If started, it must be treated as potentially listening on all interfaces.
- The last recorded network assessment found Wi-Fi classified **Public**. Task28 firewall containment remains **BLOCKED**: no PostgreSQL/Redis block rules were applied because the shell was not elevated. Docker-published PostgreSQL 5432 and Redis 6379 remain **POTENTIALLY LAN-EXPOSED**, with actual reachability **NOT VERIFIED**.
- iOS and iPad targets exist, but building/signing for physical Apple devices requires macOS and Xcode (or a remote macOS build provider). No such build was run. No Podfile was found; native plugin integration is not verified.

**No device-to-device messaging, login, registration, or real-time voice test is currently possible from the implemented application features.** A safe, health-only Android check is a future possibility after network containment and a small authorized implementation; it is not ready now.

## 1. Mobile application audit

### Platform configuration

| Platform | Configuration evidence | Status |
|---|---|---|
| Android | `applicationId` / namespace `com.amirchat.mobile` in [app/build.gradle.kts](../../apps/mobile/android/app/build.gradle.kts). SDK versions are inherited from Flutter (`flutter.minSdkVersion`, `flutter.targetSdkVersion`). | **PASS** — target configured; build/install **NOT RUN** |
| iPhone | Xcode `Runner` target, bundle ID `com.amirchat.mobile`, iOS deployment target 13.0 in [project.pbxproj](../../apps/mobile/ios/Runner.xcodeproj/project.pbxproj). | **PASS** — target configured; build/signing **BLOCKED** on this Windows-only setup |
| iPad | Xcode target sets `TARGETED_DEVICE_FAMILY = "1,2"` and [Info.plist](../../apps/mobile/ios/Runner/Info.plist) declares iPad orientations. | **PASS** — iPad is a configured target; tablet layout/device behavior **NOT VERIFIED** |

These settings establish platform targets, not proof that the app builds or runs on any physical device.

### Entry point and navigation

- [main.dart](../../apps/mobile/lib/main.dart) starts `AmirChatApp` under Riverpod `ProviderScope` and builds a localized `MaterialApp.router`.
- [app_router.dart](../../apps/mobile/lib/core/router/app_router.dart) starts at `/home`, with Home, Discover, Rooms, Moments, and Profile tabs; it also has room detail, wallet, gifts, and settings routes.
- No login, registration, account recovery, chat/conversation, or connection-diagnostic route is present.

**Status: PARTIAL** — startup/navigation and preview UI are configured, but this is not an authenticated or connected client.

### API client and local data

- [app_config.dart](../../apps/mobile/lib/core/config/app_config.dart) reads compile-time `API_BASE_URL`, defaulting to `http://localhost:3001`.
- [dio_client.dart](../../apps/mobile/lib/core/data/dio_client.dart) creates a Dio client using that URL, with 15-second connect and 30-second receive timeouts.
- Source search found no `createApiClient()` call from application features. The helper is **not wired into the app**.
- On a physical phone/tablet, `localhost` refers to that device, not the Windows PC. A future physical-device run needs a reviewed Windows LAN address; the current value is not suitable.
- [local_demo_data.dart](../../apps/mobile/lib/features/preview/data/local_demo_data.dart) contains local demo users, rooms, moments, and gifts. Screens use those collections directly. [home_repository.dart](../../apps/mobile/lib/features/home/data/home_repository.dart) is a local stub whose `checkFoundation()` always returns `true`.
- Existing widget tests cover local navigation, search, preview labels, and narrow-phone layouts. The fake Dio adapter tests simulate responses without network access; they do not prove the configured client reaches the API. Tests were not run for this read-only audit.

**App-to-API status: BLOCKED.** The app’s rendered content is a local preview; the configured client is unused.

### Health and connection status

- No mobile health request or API connection-status UI was found.
- The room preview tests explicitly expect “No voice connection”; voice-room UI is not evidence of a LiveKit session.
- The `socket_io_client` and `livekit_client` packages are listed in [pubspec.yaml](../../apps/mobile/pubspec.yaml), but no Dart application code imports or uses them.

**Status: BLOCKED** for a mobile health check; **NOT VERIFIED** on any device.

### Android permissions and HTTP

- The main [AndroidManifest.xml](../../apps/mobile/android/app/src/main/AndroidManifest.xml) does not declare `android.permission.INTERNET`.
- The debug and profile manifests do declare Internet permission. Release/merged manifest behavior was not built or inspected; do not assume a release build has the permission.
- No `usesCleartextTraffic` or `networkSecurityConfig` declaration was found in the inspected Android manifests.
- `targetSdk` is inherited from Flutter rather than pinned in this app Gradle file. If the effective target is API 28 or later, Android cleartext HTTP is denied by default unless an applicable policy permits it. The merged manifest and effective target were **NOT VERIFIED**.

For any future HTTP health-only debug test, a narrowly scoped debug-only cleartext policy may be required. Do not add a broad release exception; use HTTPS for credentials or real user data.

### iOS networking and native plugins

- [Runner/Info.plist](../../apps/mobile/ios/Runner/Info.plist) contains platform/orientation settings but no `NSLocalNetworkUsageDescription` or explicit `NSAppTransportSecurity` exception.
- No `ios/Podfile` was found in the inspected iOS tree. The Xcode project does reference Flutter’s generated Swift package integration; how the current Flutter/plugin combination resolves native plugins was not built or verified.
- The mobile package includes `livekit_client`, but no app code uses it. Any future voice feature will require validating its native iOS integration and the associated microphone (and, if video is added, camera) permission descriptions.
- Direct local-network access and HTTP transport behavior need validation on current iOS versions. Use HTTPS with normal certificate validation for any authentication or user data; do not disable ATS or accept arbitrary certificates.

**Status: PARTIAL** — iOS project files exist, but native plugin resolution, local-network privacy, transport policy, and a physical-device build are **NOT VERIFIED**.

### iPad layout adaptation

The Xcode target supports device families 1 and 2, and the Info.plist includes iPad orientations. The Dart source has flexible Flutter widgets and one narrow width check, but no `LayoutBuilder`, `OrientationBuilder`, or general tablet breakpoint/dual-pane layout was found. Existing layout tests target compact phone widths, not iPad.

**Status: PARTIAL** for platform target support; **NOT VERIFIED** for iPad usability/adaptation.

## 2. Backend source audit

### Listening and health endpoints

- [main.ts](../../apps/api/src/main.ts) enables exact-origin CORS, the global `api` prefix, an exception filter, and a validation pipe. It reads `API_PORT` (default 3001) and calls `app.listen(port)` without an explicit host.
- [environment.validation.ts](../../apps/api/src/config/environment.validation.ts) validates `API_PORT` but defines no `API_HOST` setting.
- Source-level routes in [app.controller.ts](../../apps/api/src/app.controller.ts), with the `/api` prefix, are:
  - `GET /api`
  - `GET /api/health`
  - `GET /api/liveness`
  - `GET /api/readiness`
- [app.service.ts](../../apps/api/src/app.service.ts): liveness returns API status and timestamp only; it does **not** check PostgreSQL or Redis. Readiness checks PostgreSQL via Prisma and Redis via `PING`, applies bounded timeouts, and reports degraded status if either dependency is unavailable. `/api/health` aliases readiness; `/api/readiness` returns HTTP 503 when degraded.
- Unit tests exist for health behavior, but no API process was started and no endpoint was requested.

**Status: PARTIAL** — health behavior exists in source; runtime, dependency URLs, and actual readiness are **NOT VERIFIED**.

### Implemented features versus placeholders

`AppModule` imports feature modules, but the feature controllers/services do not implement corresponding API handlers or business operations:

| Area | Source finding | Status |
|---|---|---|
| Authentication | [AuthController](../../apps/api/src/auth/auth.controller.ts) and [AuthService](../../apps/api/src/auth/auth.service.ts) are empty. | **BLOCKED** — no registration/login/session API |
| Messaging | [MessagingController](../../apps/api/src/messaging/messaging.controller.ts) and [MessagingService](../../apps/api/src/messaging/messaging.service.ts) are empty. | **BLOCKED** — no message API or persistence path |
| Rooms | [RoomsController](../../apps/api/src/rooms/rooms.controller.ts) and [RoomsService](../../apps/api/src/rooms/rooms.service.ts) are empty. | **BLOCKED** — no room API |
| Other social/product modules | Users, profiles, friends, notifications, wallet, gifts, VIP, games, families, moderation, admin, and uploads controllers/services are scaffolds without route handlers/business logic. | **BLOCKED** |
| Real-time | No server gateway/subscribe-message handler or LiveKit integration was found in `apps/api/src`. Dependencies in [apps/api/package.json](../../apps/api/package.json) do not constitute an implementation. | **BLOCKED** |

No authentication, account activation, authorization, user-to-user messaging, message persistence, real-time message updates, voice sessions, or device-to-device interaction is implemented in the inspected API source.

### CORS

[cors.policy.ts](../../apps/api/src/config/cors.policy.ts) compares browser origins against an exact allowed-origin list and accepts only HTTP/HTTPS origins. In development, [environment.validation.ts](../../apps/api/src/config/environment.validation.ts) defaults to `http://localhost:3000` and `http://localhost:3002` if `CORS_ORIGINS` is absent; production requires an explicit list. The effective runtime setting is **NOT VERIFIED** because environment files were not read and the API was not started.

Native Flutter HTTP clients are not subject to browser CORS enforcement in the same way as web browsers. For a future web browser using the LAN API, the exact web origin must be configured. CORS is not an authentication or network-isolation control.

## 3. Local network readiness and security

The following are the **last recorded findings** from [Task27](TASK27_SAFE_LOCAL_NETWORK_ISOLATION_AND_ANDROID_HEALTH_TEST_PREPARATION.md) and [Task28](TASK28_WINDOWS_FIREWALL_CONTAINMENT_REPORT.md); this source-only audit did not re-query the operating system:

- Wi-Fi was recorded as `192.168.1.3/24`, interface index 28, Windows network category **Public**. Trusted-network status remains **NOT VERIFIED**.
- Windows Firewall profiles were enabled with default inbound Block and outbound Allow. Task28 did not create its two intended rules because the PowerShell process was not elevated and firewall-rule enumeration was denied.
- PostgreSQL 5432 and Redis 6379 were Docker-published on `0.0.0.0` and `[::]`. The containers/networks/volumes were not changed by Task28. Actual remote reachability remains **NOT VERIFIED**.
- The API was not running in the last recorded assessment. Port 3001 had no listener then; current runtime state is **NOT VERIFIED** in this source-only task.

### Device-to-API requirements

For an authorized physical-device health test:

1. Owner verifies the Wi-Fi is trusted and rechecks the Windows LAN IP; do not use the historical `192.168.1.3` without revalidation.
2. Keep PostgreSQL and Redis unavailable to LAN devices. Task28 must first be retried in an owner-opened elevated session, after checking for existing rules, and the exact firewall settings must be verified. Even then, remote denial is not proven until a separately authorized safe network test confirms it.
3. Implement an explicit API host binding with a safe loopback default and reviewed opt-in for the current private Wi-Fi interface. The API currently has no host setting and may bind to all interfaces if started.
4. Permit only the intended API port (default 3001) from the trusted local subnet on the approved interface/profile; do not create router forwarding or a public tunnel.
5. Use the Windows private LAN address in a future `API_BASE_URL` override. The current physical-device URL default, `localhost:3001`, points at the device.
6. Add a debug-only liveness request/status UI. A successful liveness response proves only API-process reachability, not database, Redis, authentication, or messaging readiness.
7. Prefer HTTPS for any authenticated or personal-data traffic. Native iOS/Android local-network permission and transport policy must be reviewed as described above.

**Can API-only LAN exposure eventually be achieved without exposing DB/Redis?** **PASS WITH LIMITATIONS** in principle: explicit API interface binding plus a narrowly scoped API-only firewall rule, with separate verified blocking of TCP 5432/6379 and no router forwarding. It is **BLOCKED today** because the API host binding is unspecified, the data-service firewall rules were not applied, Wi-Fi trust is unconfirmed, and the Docker packet path has not been validated.

## 4. Device readiness

| Device | UI/platform status | API-connected status | Overall |
|---|---|---|---|
| Android phone | Flutter Android target and debug Internet permission are configured; no build/install was run. | No app API call, API not verified running, and network boundary unresolved. | **BLOCKED** for API testing; local preview configuration **PARTIAL** |
| iPhone | iOS Runner target configured, but build/signing requires macOS/Xcode or an evaluated remote macOS host. | No API call, no local-network privacy validation, and no build. | **BLOCKED** |
| iPad | Same iOS target supports iPad device family; tablet-specific layout is not validated. | Same API/network blockers as iPhone. | **BLOCKED** |

All three devices would use the same Windows LAN API address after a safe listener/policy is implemented. No device discovery, app installation, or device-to-host network request occurred.

## 5. iOS build constraints without a Mac

- Flutter iOS compilation, simulator/device deployment, Xcode project resolution, and signing require **macOS with Xcode**.
- A borrowed Mac is the most privacy-preserving route if the owner can use it locally; it still needs compatible Flutter/Xcode tooling and signing for the target devices.
- A remote macOS build service may be evaluated later, but typically involves transferring source/project files and handling Apple signing credentials, certificates, provisioning profiles, and service credentials. No provider, cost, account, or current free-tier limit was verified for this task.
- Exact Apple account/device-install entitlements and current free provisioning limitations are **NOT VERIFIED** here. Do not assume a free account is sufficient for repeatable distribution.
- No Apple account, signing assets, source upload, certificate request, or remote build was performed.

## 6. Missing work and safe execution order

1. **Network containment first:** owner verifies Wi-Fi trust and reruns Task28 from an elevated session. Confirm existing rule state before adding rules; verify exact interface/profile/LocalSubnet/port filters. Do not claim isolation until an authorized safe test proves remote reachability is denied.
2. **API bind and policy:** add a validated explicit host setting with loopback default; opt into only the current private Wi-Fi address for a separately approved test. Add only a narrowly scoped API-port rule after owner approval. Do not start the API under the current wildcard-capable configuration.
3. **Health-only Android vertical slice:** wire the existing Dio client to `GET /api/liveness` behind a debug-only diagnostic, add clear success/timeout/connection-failure handling, and ensure the request/logging carries no credentials or user data. Use a debug-only transport exception only if HTTPS is not yet available and the local network is verified/trusted.
4. **Android smoke test:** only after separate authorization for build/install, test one phone on the trusted Wi-Fi against the API liveness route. Keep database and Redis ports out of device configuration.
5. **iOS/iPad preparation:** evaluate a borrowed Mac first, validate the iOS plugin/build integration and local-network privacy/TLS requirements, obtain owner-approved signing, then test iPhone and iPad separately. Check responsive tablet layout rather than assuming it from target-family configuration.
6. **Product functionality:** implement and test authentication/session flows, user/profile APIs, message persistence and authorization, real-time updates/reconnect behavior, and voice integration before attempting any real multi-device conversation or voice test.

### Exact next task recommendation

**First action:** resume **Task28 — Narrow Windows Firewall Containment** from a normally elevated PowerShell/VS Code session. This is an owner action; this audit did not elevate or change Firewall settings.

After Task28 configuration is verified and the owner separately authorizes implementation, create:

**Task30 — Explicit Local API Binding and Debug-Only Liveness Probe**

Scope it to a safe loopback default, an explicit reviewed LAN opt-in, a debug-only mobile `GET /api/liveness` probe, and no authentication, message, database/cache, or voice feature work. Do not proceed to the physical-device smoke test until the trusted-network and API-only exposure gates pass.

## 7. Actions not performed

**PASS — read-only boundary observed.** Flutter/Dart, Android/iOS project files, NestJS source, and prior Task27/28 reports were inspected. No `.env` file or credential value was read. No Docker command, database/Redis connection, API start, build, test, SDK/dependency download, device install, firewall/network/Docker change, account creation, source transfer, deployment, or invitation occurred.

**Final status: BLOCKED** for a local three-device API test. Android/iOS/iPad project targets exist, but the application is a local preview and the LAN boundary is unresolved. B0 is not closed.
