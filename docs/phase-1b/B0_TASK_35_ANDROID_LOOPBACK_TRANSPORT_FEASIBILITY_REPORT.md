# B0 Task 35 — Android Emulator and USB Loopback Transport Feasibility

**Assessment date:** 2026-12-09  
**Mode:** Strictly read-only source review and planning  
**Overall status:** **PASS WITH LIMITATIONS** for emulator/USB transport feasibility; **BLOCKED** for a test under this task  
**Transport attempts, builds, API startup, and device checks:** **NOT RUN**

## 1. Executive decision

The existing compile-time `API_BASE_URL` can select an emulator or device-local URL without changing Dart source. The existing API source independently restricts its listener to `127.0.0.1`, which can be preserved for a standard Android Emulator host-loopback route or a wired USB ADB reverse route.

**Safest first path, conditionally:** use a standard Android Emulator with a Debug-only `API_BASE_URL` override to `http://10.0.2.2:3001`, while the API remains bound to Windows loopback. This avoids opening the API to Wi-Fi and does not require router configuration. This path is feasible only if that exact emulator type and host alias are confirmed and the app’s HTTP cleartext policy is resolved.

**For a physical Android device:** wired USB reverse forwarding is a viable alternative. With `adb reverse tcp:3001 tcp:3001`, a device request to its own loopback on port 3001 can be forwarded to the Windows host’s port 3001. The app can use its current `http://localhost:3001` default or an explicit `http://127.0.0.1:3001` override. The API process must still be running on Windows and listening only on `127.0.0.1`.

Neither path is ready to execute based on this audit: emulator/ADB availability is **UNKNOWN**, the current Debug HTTP cleartext behavior is **NOT VERIFIED**, and API runtime availability is **NOT VERIFIED**. This audit did not start the API or check active runtime state. Emulator or USB loopback testing does not remediate the separate historical risk that PostgreSQL and Redis were Docker-published on all interfaces; their current state and reachability remain **NOT VERIFIED**.

Physical-device Wi-Fi is not equivalent to either loopback path. It requires separately verified database/cache containment, trusted Wi-Fi, approved API LAN binding and firewall scope, and an approved HTTPS or narrow Debug-only HTTP policy. The API currently rejects any host other than `127.0.0.1`, so Wi-Fi access is **BLOCKED** without a separately approved source change.

## 2. Source files inspected

- `apps/mobile/lib/core/config/app_config.dart`
- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart`
- `apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart`
- `apps/mobile/android/app/src/main/AndroidManifest.xml`
- `apps/mobile/android/app/src/debug/AndroidManifest.xml`
- `apps/mobile/android/app/src/profile/AndroidManifest.xml`
- `apps/api/src/main.ts`
- `apps/api/src/config/environment.validation.ts`

No `.env` file, credential, token, or secret was read. Findings below are source-level or identified platform behavior; no live runtime, emulator, device, Firewall, Docker, or network state was queried.

## 3. Shared implementation facts

### Mobile API URL and probe

- `AppConfig.apiBaseUrl` uses compile-time `String.fromEnvironment('API_BASE_URL')`; its default is `http://localhost:3001`.
- The value is not parsed or validated as a URL. A future Debug build can supply an alternate URL at compile time without editing Dart source, but the selected value must be correct for that transport.
- The generic Dio client uses 15-second connect and 30-second receive defaults. The liveness probe overrides these to 3 seconds and 5 seconds respectively.
- The diagnostic issues only `GET /api/liveness`, after a user tap. It validates `status == "ok"` and a parseable timestamp. It sends no configured credentials, token, request body, or demo data.
- The Android Main manifest does not declare `INTERNET`; the Debug and Profile source manifests do. Merged manifests are **NOT VERIFIED**.
- No `usesCleartextTraffic` or `networkSecurityConfig` declaration is present in the inspected app manifests. Effective target SDK is inherited from Flutter and remains **UNKNOWN**.

### API listener

- `main.ts` reads `apiPort` (fallback 3001) and `apiHost` (fallback `127.0.0.1`) from validated configuration and calls `app.listen(port, host)`.
- `environment.validation.ts` defaults missing/blank `API_HOST` to `127.0.0.1` and accepts only that exact literal. Other hosts, including the Windows Wi-Fi address and wildcards, are rejected.
- Therefore, the current server source can remain loopback-only for Emulator or USB reverse testing. A physical Wi-Fi client cannot reach it while it is bound only to loopback.
- A compatible client URL does not itself start the API. A separately authorized API process must be running on Windows and listening on port 3001 (or the approved configured port) before any liveness response is possible.

## 4. Emulator feasibility

**Status: PASS WITH LIMITATIONS — source/configuration supports an override; actual availability and policy are NOT VERIFIED.**

- **URL support:** the compile-time `API_BASE_URL` can be set to `http://10.0.2.2:3001` for the standard Android Emulator environment without changing Dart source. `10.0.2.2` is the Android Emulator’s documented special alias to the host computer’s loopback interface. It is not a universal alias for every emulator product or configuration.
- **Other emulator types:** another virtual-device environment may use a different host address or networking model. Its exact host-route behavior must be confirmed from that emulator’s documentation/configuration; do not assume `10.0.2.2` works.
- **API binding:** with the standard Android Emulator host alias, the API can remain bound to Windows `127.0.0.1`; no API LAN bind is inherently needed.
- **Cleartext:** this URL is HTTP. If Android’s effective target/policy blocks cleartext, the request may fail. Target SDK and merged manifest/network policy are unknown, and no Debug-only host-scoped exception exists in the inspected source. A transport decision and variant verification are still required.
- **Exposure:** this emulator path does not intentionally create a Wi-Fi-facing API listener, and it does not require opening PostgreSQL or Redis to the emulator. It does not, however, remediate their separate historical all-interface Docker port publications. Whether Windows filtering affects this virtual host path was not tested.
- **Tooling/runtime:** emulator installation, type, availability, and host-routing configuration are **UNKNOWN**. No emulator was launched.

## 5. USB reverse forwarding feasibility

**Status: PASS WITH LIMITATIONS — theoretically compatible with the existing URL and loopback API; ADB/device/transport behavior is NOT VERIFIED.**

For a separately authorized **wired USB** test, the proposed mapping is:

```text
adb reverse tcp:3001 tcp:3001
```

- Android’s application connects to its own loopback at port 3001. The ADB reverse mapping forwards that device-side connection to the Windows host’s port 3001.
- The current `http://localhost:3001` default can use device loopback; `http://127.0.0.1:3001` can also be supplied through the existing compile-time URL override. Neither requires a Dart source change.
- The Windows API can remain bound to `127.0.0.1`; reverse forwarding does not require changing `API_HOST` to a LAN address.
- **A separate API process is still required.** It must be started by an independently authorized task and listen on the forwarded host port. This audit did not start or verify any service; runtime availability is **NOT VERIFIED**.
- A wired USB reverse mapping does not, by itself, create a Wi-Fi API listener or router exposure. Keep the ADB connection wired; do not switch to wireless debugging or configure a separate network transport. ADB/device authorization and mapping lifetime remain important access controls.
- Android cleartext policy still applies to an HTTP request made by the app. A narrowly scoped Debug-only policy or HTTPS decision may still be necessary; current effective behavior is **NOT VERIFIED**.
- Before future use, separately verify authorized ADB tooling/device pairing, the exact mapping direction and teardown, API loopback binding/port, Debug Internet permission in the merged manifest, and the selected transport policy. Do not execute those checks under this task.
- No ADB command, USB connection, pairing, reverse mapping, API startup, or device request was performed.

## 6. Physical-device Wi-Fi requirements

**Status: BLOCKED — current API validation intentionally rejects LAN binding.**

On Wi-Fi, a physical device’s `localhost` or `127.0.0.1` points to the phone, not Windows. The app would need a Windows LAN address in `API_BASE_URL`, and the API would need to listen on an explicitly approved non-loopback address. Task30’s host validator currently rejects that address, so changing only the mobile URL cannot make this path work.

Before any authorized physical-device Wi-Fi liveness test:

1. **REQUIRES SEPARATE AUTHORIZATION:** establish PostgreSQL and Redis inbound containment and verify effective reachability from another device. Do not expose these ports to the LAN.
2. **REQUIRES SEPARATE AUTHORIZATION:** owner confirms the Wi-Fi network is trusted and a separate check verifies its current profile, interface, and address.
3. **REQUIRES SEPARATE AUTHORIZATION:** approve an API-only LAN design with loopback preserved as default, exact interface/address validation, and an API firewall rule restricted to the approved device/subnet. Do not bind a wildcard or public address.
4. **REQUIRES SEPARATE AUTHORIZATION:** choose local HTTPS (preferred) or an exact-host Debug-only HTTP policy for this liveness-only request.
5. **REQUIRES SEPARATE AUTHORIZATION:** verify effective Debug/Release manifests, target SDK, and that development transport policy cannot affect Release.

No API LAN binding, firewall change, Wi-Fi confirmation, or network test occurred.

## 7. Transport comparison

| Criterion | Android Emulator | Physical Android — USB reverse | Physical Android — local Wi-Fi |
|---|---|---|---|
| **API loopback binding preserved** | **Yes**, for the standard Android Emulator host alias to Windows loopback. Other emulator implementations are **UNKNOWN**. | **Yes**, in theory; device loopback port is forwarded to the host’s loopback listener. | **No.** Windows API must bind to an approved LAN address; current validator blocks this. |
| **Physical device required** | No; virtual Android device required. Availability is **UNKNOWN**. | Yes; authorized Android device and wired USB connection required. | Yes; device and Windows PC must be on the approved Wi-Fi. |
| **LAN API exposure** | None intended; API stays loopback-bound. Actual host/virtual path not tested. | None intended for wired reverse mapping; do not enable wireless ADB. | API is reachable on the LAN by design, restricted by explicit bind/firewall policy; not currently implemented. |
| **Firewall containment dependency** | No new Wi-Fi API allow rule should be required. Existing Docker PostgreSQL/Redis exposure remains a separate unresolved risk; Windows filtering of emulator traffic is **NOT VERIFIED**. | No new Wi-Fi API allow rule should be required. Existing Docker PostgreSQL/Redis exposure remains separate; host filtering of ADB-forwarded connections is **NOT VERIFIED**. | **Yes.** Requires independently verified PostgreSQL/Redis containment and a narrowly scoped API rule; Docker packet-path behavior must be tested. |
| **HTTP/HTTPS policy required** | Yes. HTTP may be denied by effective Android policy; target SDK and merged policy are **UNKNOWN**. | Yes. Device loopback does not bypass Android cleartext policy; effective behavior is **NOT VERIFIED**. | Yes. Prefer local HTTPS; otherwise a separately approved, exact-host Debug-only HTTP policy. |
| **Required tooling** | Android Emulator of a known type, Android Debug build, API process. Availability **UNKNOWN**. | ADB, authorized USB debugging/device pairing, Android Debug build, API process. Availability **UNKNOWN**. | Android Debug build/device, trusted Wi-Fi, approved API bind/firewall configuration, API process, and verified transport policy. |
| **Main limitations** | `10.0.2.2` is not universal; current HTTP policy may block; no emulator state checked. | Requires device/ADB authorization and mapping; does not test Wi-Fi routing; HTTP policy still applies. | Additional network exposure and security gates; current API host validation rejects LAN addresses. |

## 8. Recommended first test path

**RECOMMENDED, conditional:** use a standard Android Emulator first, with a Debug-only compile-time `API_BASE_URL=http://10.0.2.2:3001`, a separately authorized API process bound to `127.0.0.1`, and the existing manual `GET /api/liveness` diagnostic. This best satisfies the stated preference to preserve API loopback, avoid router/public exposure, and avoid changing Windows Firewall for API access.

Before authorizing that test, resolve these unknowns:

- Confirm an Android Emulator is already available and is the standard Android Emulator whose host alias is `10.0.2.2`; otherwise identify that emulator’s documented host route.
- Separately choose and authorize HTTP policy or valid HTTPS configuration. The source currently has no cleartext exception, and the effective Android target/policy has not been verified.
- Confirm Debug’s merged manifest contains Internet permission and Release does not inherit unintended transport exceptions.
- Authorize API startup while retaining the validated loopback binding.

**ALTERNATIVE:** if the goal requires a physical phone before Wi-Fi testing, wired USB reverse forwarding is technically compatible with `localhost` and the loopback-only API. It requires separate ADB/device authorization and the same transport-policy and manifest checks.

**BLOCKED:** neither transport has been executed or verified. The historical PostgreSQL/Redis all-interface bindings remain an independent containment concern; emulator/USB access does not make those services safe or prove they are unreachable.

## 9. Unknowns and limitations

- **UNKNOWN:** whether an Android Emulator is installed, available, standard, or configured for host-loopback routing.
- **UNKNOWN:** whether ADB is available and whether an owner-authorized Android device can be paired over USB.
- **NOT VERIFIED:** effective Android target SDK, merged Debug/Release manifests, Internet permission, and cleartext behavior.
- **NOT VERIFIED:** current API/service runtime state, listening port, and dependency startup requirements.
- **NOT VERIFIED:** current Windows Firewall behavior for emulator virtual traffic or ADB reverse connections.
- **NOT VERIFIED:** current PostgreSQL/Redis Docker bindings and remote reachability. Existing reports are historical only.
- **BLOCKED:** physical Wi-Fi API access while API host validation accepts only `127.0.0.1`.
- **NOT VERIFIED:** any physical-device connectivity, API liveness response, database readiness, or application feature beyond the source-defined liveness probe.

## 10. Operations not performed

- No source or configuration file was modified; only this requested report was created.
- No Flutter, Gradle, or other build command was run.
- No ADB command, device connection, pairing, or reverse forwarding was performed.
- No emulator was launched or inspected.
- No API, Docker, PostgreSQL, Redis, or other service was started, stopped, or queried.
- No HTTP request, network scan, or connectivity test was made.
- No Firewall, Windows, UAC, router, network, or device setting was changed.
- No dependency, SDK, plugin, or tool was downloaded or installed.
- No `.env`, secret, credential, token, or sensitive environment value was read.
- No PC restart, Git initialization, commit, remote, CI workflow, or upload occurred.
- No protected Docker resource was modified, deleted, recreated, or restarted.

**Final status: PASS WITH LIMITATIONS** for source-level Emulator/USB feasibility; **BLOCKED** for execution and physical-device Wi-Fi. No test succeeded or was claimed. B0 is not complete.
