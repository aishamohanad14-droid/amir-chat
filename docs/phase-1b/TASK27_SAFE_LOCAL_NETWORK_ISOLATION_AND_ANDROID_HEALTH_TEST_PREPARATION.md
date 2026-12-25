ش# Task27 — Safe Local Network Isolation & Android Health-Test Preparation

**Assessment date:** 2026-12-09  
**Mode:** Read-only security assessment and planning  
**Overall status:** **BLOCKED** for Android LAN health testing  
**Network/container changes, API start, build, and device test:** **NOT RUN**

## 1. Executive decision

The local-only architecture is feasible without paid hosting, but it is **not ready to use**:

- The active Wi-Fi interface has private IPv4 `192.168.1.3/24`, but Windows classifies the current Wi-Fi network as **Public**, not Private/trusted.
- The API is **NOT RUN**: no listener on TCP 3001 was observed. Current code reads `API_PORT` (default 3001) and calls `app.listen(port)` without a host. No API host setting exists; Node’s default is an unspecified/wildcard bind, so it must be treated as potentially all-interface if started.
- PostgreSQL 5432 and Redis 6379 containers are running and healthy, and Docker publishes them on `0.0.0.0` and `[::]`. The ActiveStore Windows Firewall profile defaults to inbound Block and no enabled inbound rule matching those ports or wildcard local ports was found. This weighs against inbound access, but actual LAN reachability was not tested and remains **NOT VERIFIED**.
- The current Docker Compose port mappings are **not loopback-only**. Do not expose these ports to Android. The regular Postgres and Redis containers are connected to the same non-internal Docker bridge and have named data volumes; the isolated B0 Postgres is on its own internal network and has no published host port.
- Flutter has a compile-time `API_BASE_URL`, and a Dio client helper exists. No current app feature calls the client; there is no health-check UI or verified Android-to-API request.

**Preferred isolation approach in principle:** a narrowly scoped Windows Firewall rule blocking TCP 5432/6379 from remote local-subnet addresses preserves container IDs, networks, and volumes. It is not authorized here and must be validated against Docker Desktop’s packet path. A Private-profile API allow rule would not apply while the current Wi-Fi profile remains Public.

**No remediation is authorized or applied.** Neither firewall rules nor Docker bindings were changed. Android health testing should remain blocked until the owner approves a network-containment plan and the API probe/configuration work.

## 2. Current network profile and adapters

Read-only Windows networking queries found:

| Interface | State | IPv4 address | Prefix | Windows network category |
|---|---|---:|---:|---|
| Wi-Fi — Intel Dual Band Wireless-N 7265 | Up | `192.168.1.3` | `/24` | **Public** |
| `vEthernet (WSL)` | Up | `172.24.176.1` | `/20` | Virtual adapter |
| `vEthernet (Default Switch)` | Up | `172.29.64.1` | `/20` | Virtual adapter |

The Wi-Fi interface is connected to the Internet, but its Windows network category is Public. The network name/SSID is intentionally omitted. The WSL/Default Switch addresses are virtual interfaces, not the phone’s intended Wi-Fi route.

**Trusted private Wi-Fi:** **NOT VERIFIED.** The current profile is Public. No network-profile or adapter settings were changed. Do not add a Private-profile API rule until the owner confirms the Wi-Fi is trusted and separately authorizes any profile change.

## 3. Current listener findings

Read-only `Get-NetTCPConnection -State Listen` snapshot:

| Port | Local addresses observed | Current assessment |
|---:|---|---|
| 3001 | No listener | API **NOT RUN** |
| 5432 | `::`, `::1` | PostgreSQL listeners exist; Docker also reports host-wide published bindings |
| 6379 | `::`, `::1` | Redis listeners exist; Docker also reports host-wide published bindings |

No application request or TCP connection to any service was attempted. Listener state alone does not establish remote reachability.

## 4. Docker port bindings and exposure classification

The Docker CLI/daemon was available. `docker ps`, filtered `docker inspect`, and `docker network inspect` were used read-only. No environment configuration, container logs, database contents, or credentials were inspected.

| Service | Current container ID | State | Published host ports | Network / volume | Classification |
|---|---|---|---|---|---|
| AMIR CHAT PostgreSQL | `28b7905bd3c06c8be06f0f36f25ba0ab7bb13767c2c4a6b5dc45b9e08f5e04ba` | Running, healthy | `0.0.0.0:5432` and `[::]:5432` → container 5432 | `amir-chat_default` (bridge, `Internal=false`); volume `amir-chat_postgres_data` → `/var/lib/postgresql/data` | **POTENTIALLY LAN-EXPOSED**; Windows Firewall appears to block inbound by default, but actual reachability is **NOT VERIFIED**. **PUBLIC EXPOSURE NOT VERIFIED.** |
| AMIR CHAT Redis | `e9d5ffe65e0d91d8167806777ba0ee7a75db630056911914036eca96bb6eee07` | Running, healthy | `0.0.0.0:6379` and `[::]:6379` → container 6379 | `amir-chat_default` (bridge, `Internal=false`); volume `amir-chat_redis_data` → `/data` | **POTENTIALLY LAN-EXPOSED**; Windows Firewall appears to block inbound by default, but actual reachability is **NOT VERIFIED**. **PUBLIC EXPOSURE NOT VERIFIED.** |
| AMIR CHAT Phase 2 test PostgreSQL | `c5a3cc31d02f492f6959b94b5a815527d32bffc91ce4dafdda686c89a2c2ff92` | Running, healthy | No published host port shown; only container port 5432 | `amir-chat-phase2-test_internal` (bridge, `Internal=true`); volume `amir-chat-phase2-test_pgdata` → `/var/lib/postgresql/data` | **SAFE FOR LOCAL-ONLY USE** with respect to direct host-port publication; do not connect to it from devices. **PUBLIC EXPOSURE NOT VERIFIED.** |

Network identifiers observed:

- `amir-chat_default`: `babd6fd7f811cc464d9c3eb9b3eeb2c5558e71b5d34b3c21019bff5bbd172434`
- `amir-chat-phase2-test_internal`: `46c53ccff64c60b6930a284188ab96ba4f0a1c09dd72d29ec7fa9c4471a6f3bb`

Port declarations in [compose.yaml](../../infrastructure/docker/compose.yaml) are `"5432:5432"` and `"6379:6379"` with no loopback host address. Docker reports the resulting IPv4/IPv6 all-interface bindings. The current snapshot is the resource inventory for this assessment; no container, network, volume, image, or context was modified.

### Public exposure

**PUBLIC EXPOSURE NOT VERIFIED.** The Wi-Fi address is private RFC1918 space and the Windows profile is Public. Router configuration, UPnP, and any upstream port forwarding were not inspected, and no Internet or remote-network probe was made. Do not interpret the all-interface Docker binding as proof of Internet reachability; do treat it as an unsafe LAN binding until containment is explicitly verified.

## 5. Existing Windows Firewall policy

Read-only ActiveStore inspection found:

- Domain, Private, and Public Firewall profiles are enabled.
- All three profiles have default inbound action **Block** and default outbound action **Allow**.
- Current Wi-Fi is classified **Public**.
- No enabled inbound rule matching local TCP ports 3001, 5432, or 6379 was found.
- No enabled inbound rule with wildcard local port (`Any`) was found in the inspected ActiveStore query.
- No firewall rules were added, edited, enabled, disabled, or deleted.

**Assessment:** Windows Firewall policy appears to restrict unsolicited inbound connections on the active Public profile. The lack of matching allow rules is evidence against an allowed inbound path. However, the Docker host-publishing path and effective reachability were not tested from another device, so the services remain **POTENTIALLY LAN-EXPOSED / NOT VERIFIED** rather than proven blocked.

For the future design, a Private-profile API allow rule is only appropriate after the owner confirms that this is a trusted Wi-Fi network and authorizes any needed profile change. A Private-profile rule would not match the current Public profile. No public-profile allow rule is recommended for this test.

## 6. Protected-resource inventory and preservation

The following actual IDs/names were recorded from the current read-only Docker inventory:

- PostgreSQL container ID `28b7905bd3c06c8be06f0f36f25ba0ab7bb13767c2c4a6b5dc45b9e08f5e04ba`; volume `amir-chat_postgres_data`; network `amir-chat_default`.
- Redis container ID `e9d5ffe65e0d91d8167806777ba0ee7a75db630056911914036eca96bb6eee07`; volume `amir-chat_redis_data`; network `amir-chat_default`.
- Phase 2 test PostgreSQL container ID `c5a3cc31d02f492f6959b94b5a815527d32bffc91ce4dafdda686c89a2c2ff92`; volume `amir-chat-phase2-test_pgdata`; network `amir-chat-phase2-test_internal`.

All three were running and healthy at the snapshot. No lifecycle or configuration operation occurred, so this assessment left all recorded container identities, volume attachments, and network membership unchanged. This is not a before/after comparison with Task26 IDs; Task26 did not record full IDs.

## 7. PostgreSQL/Redis isolation options

Neither option was applied. Both require separate owner authorization because this task is read-only.

| Consideration | Option A — loopback-only Docker host-port bindings | Option B — narrowly scoped Windows Firewall block |
|---|---|---|
| Design | Bind host ports only to `127.0.0.1` (and review IPv6 loopback) rather than wildcard interfaces, e.g. conceptually `127.0.0.1:5432:5432` and `127.0.0.1:6379:6379`. | Explicitly block inbound TCP 5432/6379 from remote local-subnet addresses on relevant active profiles, while retaining host-local API access. Do not create an API allow rule yet. |
| Security property | Strongest network boundary at Docker host publication: other LAN devices do not receive a host listener on those ports. | Adds a host firewall policy boundary even while Docker retains all-interface bindings. |
| Container identity | **Not preserved.** Published-port bindings are container host configuration; changing them requires container recreation/Compose lifecycle. Existing IDs will change. | Preserved; no Docker container/network/volume lifecycle change is intrinsically required. |
| Volumes/data | Named volumes may remain attached if the same Compose project/volume names are retained, but this is not guaranteed by the report. Verify volume mapping and take an approved backup before any recreation. | Preserved; no data-volume change expected. |
| Local API connectivity | Windows-host API can normally continue using loopback ports; verify after an approved change. Phone cannot connect to those ports. | Loopback host access is expected to remain available, but Docker Desktop/WFP path behavior must be validated. |
| Verification | Inspect new `docker ps` published bindings and verify original named volumes/network/data identity under separate approval. No DB content query is required for binding inspection. | Inspect exact enabled rule scope/action/profile and current port binding. Verify local API readiness through its normal dependency checks after authorization. Any remote negative probe to DB/Redis requires separate explicit authorization; none is proposed or performed here. |
| Rollback | Revert port declarations and recreate again; container IDs change again. Volume/data restoration may be needed if misapplied. High lifecycle/data risk. | Remove only the new specifically identified firewall rule(s); existing container identity and volumes remain. Confirm local access after rollback. |
| Current-task suitability | **BLOCKED** — changes protected container configuration/identity and requires recreation, which is prohibited. | **BLOCKED now**, but safest in principle without changing protected Docker resources. Firewall modification is prohibited here; current Public profile and Docker Desktop matching behavior need owner review. |

**Conclusion:** Option B is the preferred first containment approach if the owner’s priority is to preserve protected Docker identities and volumes. This is a design preference, not permission to change Firewall rules. Current default-block evidence is favorable, but does not constitute a verified off-host denial. Option A provides stronger binding-level isolation but cannot be performed without recreating protected containers; it requires a separately authorized task and explicit data/identity safeguards.

## 8. API host-binding analysis

Current source evidence:

- [main.ts](../../apps/api/src/main.ts) reads the validated `API_PORT`, defaults to 3001, and calls `app.listen(port)` with no hostname.
- [environment.validation.ts](../../apps/api/src/config/environment.validation.ts) validates `API_PORT`; it has no `API_HOST` field or validation.
- `main.ts` sets the global `/api` prefix.
- [app.controller.ts](../../apps/api/src/app.controller.ts) implements `GET /api`, `GET /api/health`, `GET /api/liveness`, and `GET /api/readiness`.
- `/api/liveness` returns API-process status and timestamp. `/api/health` aliases readiness and checks PostgreSQL and Redis. Readiness can return 503 when dependencies are unavailable.
- No API listener was observed on 3001 at the current snapshot.

Node’s `server.listen()` behavior when no host is supplied is an unspecified-address bind (commonly `::` and/or `0.0.0.0`). Therefore, if started, the existing code should be treated as **potentially all-interface**, not loopback-only. A later code change should make host binding explicit and opt-in:

1. Keep the safe default on loopback for ordinary local development.
2. For an authorized LAN test, set an explicit current private Wi-Fi address (currently observed as `192.168.1.3`) or another reviewed private-interface strategy; do not bind to a public address or leave a wildcard binding without an equally narrow firewall policy.
3. Keep TCP 3001 as the only device-facing API port. Permit only the trusted local subnet and an owner-approved Private profile after the network is verified as trusted.
4. Keep 5432/6379 inaccessible from devices; API-to-database/cache access should remain host-local.

`192.168.1.3` is DHCP-origin and may change. Do not create a router reservation or change network settings in this task. A future task must re-check the current address immediately before configuring a LAN listener.

## 9. Android health-probe source analysis

| Question | Finding |
|---|---|
| Can `API_BASE_URL` be supplied at build/run time? | **PASS.** [app_config.dart](../../apps/mobile/lib/core/config/app_config.dart) uses `String.fromEnvironment('API_BASE_URL')`, defaulting to `http://localhost:3001`; a future `flutter run/build --dart-define=API_BASE_URL=...` can override it. |
| Does a physical device’s `localhost` reach Windows? | **FAIL.** It refers to the Android device itself. The value must be the Windows private LAN host address. |
| Can the existing Dio helper be reused? | **PARTIAL.** [dio_client.dart](../../apps/mobile/lib/core/data/dio_client.dart) creates a Dio client with the configured base URL and 15-second connect/30-second receive timeouts. It has no auth headers/interceptors and no feature currently calls it. |
| Is there an actual application health request? | **FAIL.** Source search found no `createApiClient()` call or HTTP request in mobile features. |
| Is health status shown in the UI? | **FAIL.** No health-diagnostic screen or status state exists. |
| Is device-to-API communication verified? | **NOT VERIFIED.** No API listener, build, device install, or request was run. |

### Suggested debug-only health behavior (not implemented)

- Use the existing Dio helper to make a single `GET /api/liveness` request. The API’s current liveness response contains only a status and timestamp; it does not prove PostgreSQL/Redis readiness.
- Show:
  - **Connected:** HTTP success and a valid response object with `status == "ok"`.
  - **Connection failed:** socket/DNS/refused connection error.
  - **Timeout:** Dio connect or receive timeout.
  - **Invalid response:** non-success status, unparsable body, or missing/unexpected status field.
- Display only the category and elapsed time (and optionally the non-secret status/timestamp). Do not display/log authorization headers, request headers, tokens, passwords, full response bodies, or full Dio exception objects. Do not add credentials to a liveness request.
- Gate the diagnostic route/control behind Flutter `kDebugMode`; do not include it in a release UI. Keep any HTTP allowance in Android debug-only manifest/network-security configuration and verify the merged release manifest has no cleartext allowance. Do not add a broad exception to the main manifest.
- A `--dart-define` value changes configuration only. It does not create a call, UI, or proof of network connectivity.

### Android HTTP restrictions

The main Android manifest does not declare `INTERNET`; the debug manifest does. No inspected manifest declares `usesCleartextTraffic` or a custom network-security configuration. The effective target SDK is Flutter-provided, not pinned in the app Gradle file. If the effective target is Android 9/API 28 or later, cleartext HTTP is denied by default unless an applicable policy explicitly permits it. A private IP URL over HTTP may therefore fail even with a valid route. No merged manifest was generated/inspected during this task.

## 10. HTTP versus HTTPS/WSS testing policy

### Level 1 — health-only smoke test

For a single, non-sensitive `GET /api/liveness` from a debug build, temporary HTTP **could** be considered only if all of these are true:

- Wi-Fi is verified as trusted and isolated from guest/public networks.
- Windows permits only the API port from the trusted local subnet.
- PostgreSQL/Redis are blocked from remote subnet access.
- The request contains no credentials, tokens, personal data, or message content.
- HTTP is permitted only in the debug build/configuration and removed from release settings.
- The diagnostic never logs sensitive request/response data.

This is a constrained diagnostic exception, not the recommended transport for real app use. The current Windows Wi-Fi profile is Public and the current data-service bindings are wildcard, so these conditions are **not met** today.

### Level 2 — authentication and messaging tests

Require HTTPS/WSS. The API currently listens using plain HTTP only; a future design must terminate TLS at the API or at a local reverse proxy while exposing only the approved device-facing port. Use a certificate whose SAN matches the chosen private LAN host/IP and install/trust the issuing local CA on each test device:

- Android: use a debug-only trust-anchor policy for the local test CA if required; do not accept arbitrary certificates.
- iOS: include an accurate `NSLocalNetworkUsageDescription`, handle the local-network permission, and install/trust the CA using the approved device profile/certificate flow.
- Both: retain normal certificate validation. Do not disable ATS, use `NSAllowsArbitraryLoads`, accept all certificates, or send credentials/messages over HTTP.

No TLS certificate, reverse proxy, manifest, or trust setting was configured.

## 11. Future staged verification plan

All stages are future work and require separate authorization.

### Stage A — local containment

1. Owner chooses Option A or B and explicitly approves any Firewall or protected Docker changes.
2. Recheck container IDs, networks, volumes, bindings, active profile, and firewall rules.
3. Establish that remote-device access is denied for 5432/6379 without attempting database authentication or issuing Redis commands. Inspect bindings and effective firewall scope; any off-host TCP probe would need a separate explicit authorization because it is prohibited in Task27.
4. Confirm Windows-host local development dependencies remain available using an authorized API readiness check; do not modify or recreate resources during this Task27 assessment.

### Stage B — API readiness

1. Add and validate an explicit API host setting; default safely to loopback.
2. Owner verifies the trusted network category and authorizes a narrowly scoped policy for only TCP 3001.
3. Start the API only in a separately authorized task.
4. Inspect the listener address and port; test local `/api/liveness`, then `/api/health` if approved. Keep data-service ports unavailable to devices.

### Stage C — one Android device

1. Confirm toolchain/device availability (`flutter doctor -v`, `flutter devices`) after approval.
2. Build/install only after a separate build/install authorization.
3. Use a private LAN `API_BASE_URL`; make the debug health request.
4. Record status category, request duration, device/OS/app version, and sanitized failures only.
5. Verify the app health screen does not report “Connected” for timeout, connection failure, or invalid response cases.

### Stage D — iPhone/iPad

Keep separate. Requires an approved macOS/Xcode or cloud macOS route, iOS plugin/Podfile validation, signing, source-transfer approval if cloud-hosted, local-network permission, and TLS/debug transport setup. No source transfer or account creation is approved.

Registration/login, message persistence, realtime messaging, and reconnect scenarios remain **BLOCKED** by missing product features even after a liveness smoke test passes.

## 12. Exact future commands — NOT EXECUTED

These are templates for separately authorized work. The current task did not execute them. Do not paste credentials into shell history. Do not use database/Redis commands or connect phones to ports 5432/6379.

### Read-only host checks

```powershell
Get-NetConnectionProfile
Get-NetAdapter | Where-Object Status -eq 'Up'
Get-NetIPAddress -AddressFamily IPv4
Get-NetTCPConnection -State Listen |
  Where-Object { $_.LocalPort -in @(3001, 5432, 6379) } |
  Select-Object LocalAddress, LocalPort
Get-NetFirewallProfile -PolicyStore ActiveStore
```

Read-only Docker inventory, with no environment/configuration output:

```powershell
docker ps --no-trunc --format '{{.ID}}|{{.Names}}|{{.Image}}|{{.Status}}|{{.Ports}}'
docker inspect --format '{{.Id}}|{{.Name}}|{{.State.Status}}|{{range $n, $net := .NetworkSettings.Networks}}{{$n}};{{end}}|{{range .Mounts}}{{.Name}}:{{.Destination}};{{end}}' <CONTAINER_ID>
```

### Future API checks (only after API host configuration and network policy are implemented/approved)

```powershell
Set-Location 'C:\Users\HP\Desktop\amir\amir-chat'
$env:API_HOST = '192.168.1.3'
$env:API_PORT = '3001'
pnpm --filter api start:dev
```

`API_HOST` is **not supported by current code**; setting it now would have no effect. These commands are valid only after an authorized implementation adds host validation/binding and dependencies are configured. Do not start the API under the current unrestricted binding/network conditions.

Local-only liveness check after a separately authorized API start:

```powershell
Invoke-RestMethod -Uri 'http://127.0.0.1:3001/api/liveness'
```

### Future Android debug health test (after app health UI, transport policy, and network containment)

```powershell
Set-Location 'C:\Users\HP\Desktop\amir\amir-chat\apps\mobile'
flutter run -d <ANDROID_DEVICE_ID> --dart-define="API_BASE_URL=http://<WINDOWS_PRIVATE_LAN_IP>:3001"
```

This HTTP example is for a health-only debug build with the narrowly scoped debug exception described above. For authentication or messaging, replace it with an approved trusted HTTPS endpoint; do not bypass certificate verification. `flutter run` builds and installs, so it must remain unexecuted until separately authorized.

No command to edit firewall rules or change Docker port bindings is provided; both require explicit owner approval, and Option A requires protected container recreation.

## 13. Owner approvals required

Before any implementation or test:

- Confirm that the current Wi-Fi network is trusted and approve any network-profile change.
- Choose and separately authorize the DB/Redis isolation approach. Option A changes protected container identities; Option B changes Windows Firewall policy.
- Approve API host-binding/configuration changes and a narrowly scoped API-only access policy.
- Approve Flutter source/Android debug network-policy changes and the debug health UI.
- Approve any build, ADB/USB installation, device configuration, or test data.
- For HTTPS, approve local CA issuance/trust installation and certificate handling.
- For iPhone/iPad, separately approve Mac/cloud builder use, Apple signing/account costs, and any source-code transfer.

## 14. Risks, unknowns, and rollback considerations

- **Reachability:** actual Wi-Fi reachability of PostgreSQL/Redis is **NOT VERIFIED**. No remote connectivity test was made. Public Internet exposure is also **NOT VERIFIED**; router/UPnP state was not inspected.
- **Network trust:** current Wi-Fi is classified Public; whether it is owner-trusted is **NOT VERIFIED**.
- **Firewall path:** effective inbound policy is default Block with no matching enabled allow rules found, but Docker Desktop/WFP reachability was not tested. Firewall-policy behavior around Docker port proxying remains **NOT VERIFIED**.
- **API:** not running; no API host configuration; port 3001 is currently not listening.
- **Android:** no APK build, install, device enumeration, merged manifest inspection, or health request was performed.
- **Protected resources:** changing Docker bindings requires container recreation and changes container identity; named-volume persistence is expected only if the existing names/project mapping are retained and must not be assumed without owner-approved validation/backup.
- **Firewall rollback:** a future Firewall approach should create narrowly named rules and record their exact scope; rollback should remove only rules created by that authorized task. Do not disable the entire Firewall.
- **API rollback:** restore safe loopback default and remove only the approved API allow rule. Do not leave an all-interface listener after a test.
- **No implementation occurred.** B0 and all product-level auth/messaging gates remain outside this task.

## 15. Recommended next task

**Recommended next task:** owner-approved local containment design and change plan, with no API start until the data-service boundary is resolved. Because preserving protected container identities is a priority, first evaluate a narrowly scoped Firewall block for remote local-subnet traffic to 5432/6379 while preserving loopback use. The current Public network profile and Docker Desktop packet path require explicit owner review; this report does not authorize applying that rule.

After containment is separately authorized and verified, implement the API host setting and a debug-only `/api/liveness` probe, then test one Android device. Keep iOS/iPad build work separate.

## 16. Actions not performed

**PASS — read-only boundary observed.** The current Windows profile/adapters/private addresses, TCP listeners, active Firewall profile/defaults/rule metadata, Docker container identities/port mappings/mounts/network identifiers, and relevant source/configuration were inspected. Docker was queried only with read-only `ps`, `inspect` formatting, and `network inspect`. No `.env` file or credential value is included in this report. No Docker lifecycle/configuration, database/Redis access, remote-device probe, API start, Firewall/network change, source edit other than this requested report, Flutter/ADB command, build/install/test, software installation, account, source transfer, or invitation occurred. All protected Docker resources were left unchanged.

**Final status: BLOCKED for LAN Android health testing; PostgreSQL/Redis are POTENTIALLY LAN-EXPOSED by binding, while Windows Firewall appears to default-block inbound traffic. Actual reachability remains NOT VERIFIED.**

## Official references consulted

- [Docker Compose port publishing](https://docs.docker.com/compose/how-tos/networking/)
- [Docker container inspection](https://docs.docker.com/reference/cli/docker/container/inspect/)
- [Windows Firewall profiles and default actions](https://learn.microsoft.com/en-us/powershell/module/netsecurity/get-netfirewallprofile)
- [Windows Firewall rules](https://learn.microsoft.com/en-us/powershell/module/netsecurity/get-netfirewallrule)
- [Node.js `server.listen()`](https://nodejs.org/api/net.html#serverlistenport-host-backlog-callback)
- [Android network security configuration](https://developer.android.com/privacy-and-security/security-config)
- [Apple App Transport Security](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity)
- [Apple local network privacy](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
