# B0 Task 32A — Android Transport and Network Containment Design

**Date:** 2026-12-09  
**Mode:** Strictly read-only investigation and planning  
**Implementation status:** **NOT RUN**  
**Android physical-device liveness test:** **BLOCKED**

## 1. Executive recommendation

The safest minimal path is staged; do not enable API LAN binding yet.

1. **RECOMMENDED — first test without Wi-Fi LAN exposure:** after separate authorization, use an Android Emulator host alias or USB reverse forwarding to reach a Windows API bound only to loopback. This can test the Android client and API liveness route while avoiding a Wi-Fi-facing API listener, but it does **not** validate the intended physical-phone-over-Wi-Fi route.
2. **RECOMMENDED — containment for future LAN work:** first try the two narrowly scoped Windows Firewall inbound block rules for TCP 5432 and 6379, subject to normal elevated access and complete rule preflight. Treat them as a hypothesis until an authorized off-device TCP reachability test confirms Docker Desktop traffic is blocked.
3. **RECOMMENDED — actual physical Wi-Fi test transport:** prefer local HTTPS using a host certificate with a SAN matching the exact approved LAN hostname/IP, trusted only by the debug app/test device. Keep the CA private key off the device and out of the repository.
4. **ALTERNATIVE — one liveness-only Wi-Fi request:** a host-scoped, debug-only cleartext exception can be considered if local HTTPS is impractical. It must not be broad, must not be used for credentials or personal data, and must be verified absent from Release.
5. **BLOCKED — API exposure:** Task30 accepts only `127.0.0.1`. Any explicit LAN opt-in requires separate approval and must wait until database/cache containment and trusted Wi-Fi gates are independently verified.

Historical reports are not live state. The last reported Wi-Fi profile was Public; Task27 recorded Docker-published PostgreSQL 5432 and Redis 6379 on all interfaces; Task28 applied no containment rules. Therefore the database/cache ports remain **POTENTIALLY LAN-EXPOSED**, Firewall containment is **NOT VERIFIED**, and no network safety conclusion is justified.

## 2. Evidence and limits

This design uses only existing Task27–Task31 reports and relevant checked-in API/Android source. No current Windows, Firewall, Docker, interface, listener, emulator, or device state was queried.

Historical facts:

- Task30’s current source accepts only `API_HOST=127.0.0.1`; the API’s LAN binding is disabled.
- The mobile diagnostic is manual and calls only `GET /api/liveness`. `API_BASE_URL` defaults to `http://localhost:3001`.
- The Android `src/debug` and `src/profile` manifests declare `INTERNET`; `src/main` does not. The merged manifests and effective target SDK were not verified.
- No broad cleartext exception was found in the inspected Android source.
- Task27 last recorded Wi-Fi as Public and Docker published the main PostgreSQL/Redis ports on all interfaces.
- Task28 was blocked before any rule creation. Task28B found a direct local Administrators membership but a filtered medium-integrity token; UAC was enabled. Domain/Entra join was not indicated, while MDM/local policy management remained unknown.
- Task31 did not run builds, tests, network requests, or live OS/Docker/Firewall queries. It retained network containment as **NOT VERIFIED**.

All current-state questions that require an OS, build, or network query remain **NOT VERIFIED**.

## 3. Android transport options

| Option | Security | Complexity | Required changes (future, separately authorized) | Physical-device suitability | Release-build isolation | Current blockers | Recommendation |
|---|---|---|---|---|---|---|---|
| **A — Local HTTPS** | Strongest choice for Wi-Fi transport; encrypts the liveness request and response. Correct certificate validation prevents LAN impersonation. | Medium/high: issue and protect a local CA, configure a TLS endpoint, trust the CA for the debug app/device, handle SAN and certificate lifecycle. | HTTPS listener or local TLS terminator; certificate with exact DNS/IP SAN; debug-only trust configuration if using a private CA; `API_BASE_URL=https://...`; no certificate-validation bypass. | **Yes**, once API-only exposure and Wi-Fi gates pass. | Strong: keep the private CA trust anchor/configuration in the Debug source set only; Release uses normal system trust and no private test CA. Verify merged output. | API is loopback-only/plain HTTP in current source; Wi-Fi trust and containment are unresolved; device certificate behavior not verified. | **RECOMMENDED** for actual physical-device Wi-Fi testing. |
| **B — Debug-only HTTP policy** | Acceptable only for a single non-sensitive liveness call on a verified trusted LAN after the DB/Redis ports are contained. Traffic is readable/alterable on the network; not suitable for credentials or user data. | Low/medium if an exact host can be scoped; risk rises sharply if a broad cleartext switch is used. | Debug-only `network_security_config` and Debug manifest reference, scoped to the exact approved host; leave Main/Release unchanged; verify merged Debug and Release manifests and runtime policy. Keep only the manual liveness call. | **Yes**, for that narrow smoke test after all network gates. | Can be isolated with Android Debug source-set resources/manifest; isolation must be proven in merged Release. Do not add a Main-manifest `usesCleartextTraffic=true` or unrestricted cleartext policy. | Current diagnostic uses HTTP, but no cleartext policy exists; target SDK and merged manifests are unknown; network risks unresolved. | **ALTERNATIVE; REQUIRES SEPARATE APPROVAL.** |
| **C1 — Android Emulator host alias** | Avoids exposing API to Wi-Fi if the API stays bound to Windows loopback. Emulator-to-host traffic still needs transport policy; do not assume Windows Firewall/Docker behavior. | Low/medium if an emulator is already available; emulator/device availability is **NOT VERIFIED**. | Debug `API_BASE_URL` uses the emulator’s host-loopback alias (commonly `10.0.2.2`) instead of `localhost`; use HTTPS or a scoped Debug-only HTTP policy. | **No** for physical-device Wi-Fi path; emulator-only. | Debug-only URL/transport settings can remain separate; verify release configuration. | Emulator installation/availability and host routing are unknown; API has not been started; transport policy is unresolved. | **RECOMMENDED** as an earlier client/UI liveness check, not as proof of physical Wi-Fi readiness. |
| **C2 — USB/ADB reverse forwarding** | Can preserve Windows API loopback binding and avoid Wi-Fi API exposure; forwarding is limited to the connected device/session. USB debugging and the forwarding path introduce their own device trust and local-access risks. | Medium; requires USB/ADB authorization and a controlled device pairing. | Separately authorized ADB connection/reverse mapping for the API port; device URL targets its own loopback; API remains on `127.0.0.1`; transport policy still applies. | **Yes**, on a physical Android device over USB; **not** a Wi-Fi LAN test. | Debug-only use can be isolated; verify Release does not include debug diagnostic/transport configuration. | No ADB/device status was checked; task forbids connecting/configuring; API remains stopped and loopback-only. | **ALTERNATIVE** for testing the physical app before Wi-Fi exposure is approved. |

### Option A — local HTTPS design

- **RECOMMENDED:** use a dedicated development CA and issue a server certificate for the exact local API name or IP. The certificate SAN must match the URL used by the app; do not rely on a common name or disable hostname verification. If using a numeric LAN URL, the certificate needs a matching IP SAN. DHCP address changes can invalidate that match.
- **RECOMMENDED:** keep the CA private key protected on the owner-controlled Windows host, outside the project, logs, backups shared with others, and test devices. Distribute only the public CA certificate or the public certificate chain.
- **RECOMMENDED:** scope private-CA trust to the Debug variant and the intended API host where the Android network-security configuration allows it. Release should use the normal public/system trust store, not the private development CA.
- **NOT RECOMMENDED:** install a root CA system-wide on a daily-use device when app-scoped debug trust is practical. If system installation is unavoidable, get separate owner approval, document which device received it, and remove it after the test.
- **NOT RECOMMENDED:** accept every certificate, disable hostname checking, bypass certificate pinning, embed the CA private key, or trust arbitrary user certificates in Release.
- **REQUIRES SEPARATE APPROVAL:** enable/configure TLS termination for the API or a local reverse proxy. No certificate or service was created in this task.

### Option B — debug-only HTTP design

- **ALTERNATIVE:** define a Debug source-set network-security resource and reference it only from `src/debug/AndroidManifest.xml`. Scope cleartext permission to the exact selected API host; do not permit all domains or set a broad Main-manifest `usesCleartextTraffic=true`.
- The current device URL is not usable as-is: `localhost` on a physical device points back to the device. A LAN host value is unknown until rechecked in an authorized task.
- Android network-security domain matching for the eventual chosen host and effective target SDK must be verified through supported build/manifest tooling before use. If the exact host cannot be narrowly represented, do not widen the exception to “solve” the test.
- **RECOMMENDED:** keep the diagnostic manual and liveness-only, with no credentials, personal data, or sensitive response content. HTTP must not be used for later authentication or messaging.
- **REQUIRES SEPARATE APPROVAL:** any manifest/resource change and the subsequent merged-manifest verification. None was implemented here.

### Option C — emulator or USB

- **RECOMMENDED:** use emulator host routing first if available, with the API bound only to `127.0.0.1`; this tests the app’s request flow without opening a Wi-Fi LAN listener. The special emulator host alias is not the physical Windows LAN address and does not establish phone-to-PC Wi-Fi reachability.
- **ALTERNATIVE:** USB reverse forwarding can route a physical device’s loopback request to the Windows host’s loopback API port. It can reduce API exposure compared with a LAN bind but does not validate Wi-Fi routing, Windows Wi-Fi Firewall policy, or the phone’s local-network path.
- Both alternatives still require resolving HTTP/TLS policy for the selected URL. Neither should be tried until separately authorized; no ADB, emulator, device, forwarding, or service check was run.

## 4. PostgreSQL and Redis containment

Historical Task27 inventory: main PostgreSQL host port 5432 and Redis host port 6379 were published on `0.0.0.0` and `[::]`; their containers were on a non-internal bridge with named volumes. The B0 test PostgreSQL was separate, on an internal network and without a published host port. Task28 recorded that no Firewall rules were changed and remote reachability was not tested.

| Option | Security and behavior | Resource/data impact | Verification limits | Recommendation |
|---|---|---|---|---|
| **1 — Narrow Windows Firewall inbound block rules** | Two separate rules: inbound Block, TCP, local port 5432 or 6379, remote `LocalSubnet`, exact current Wi-Fi interface, Public profile while that profile is active. This aims to block other local-network devices without changing loopback or Docker bindings. | Lowest impact to containers, networks, volumes, and host-local mappings. Requires administrative Firewall access. | Docker Desktop may route/translate published-port traffic through WSL/Hyper-V, another interface, or a proxy. The Wi-Fi interface/LocalSubnet filter might not match the packet path. Rule listing alone does not establish effective blocking. | **RECOMMENDED** as the first, least-disruptive containment attempt, only after preflight and separate authorization. Not proof by itself. |
| **2 — Loopback-only Docker host-port binding** | Publish each service only on host loopback (review IPv4 and IPv6 loopback behavior). Stronger host publication boundary; LAN devices should not connect through a host-wide binding. | Requires changing Compose/container host configuration and recreating containers; container IDs change. Named volumes may persist only if project/volume identities are preserved and verified. Data-loss or identity risk is materially higher. | Inspect new bindings and validate host-local access; preserve data with an owner-approved backup plan. Requires actual lifecycle permission, prohibited in this task. | **NOT RECOMMENDED** as a shortcut; **REQUIRES SEPARATE APPROVAL** and a documented backup/identity plan if Firewall containment is ineffective. |
| **3 — Other Docker Desktop containment** | Task27 documents an existing isolated B0 PostgreSQL on an internal network with no published port. That is evidence for that specific test service only, not a supported drop-in solution for the regular PostgreSQL/Redis resources. | Changing service network mode, membership, or publication can require container recreation and change protected resource identity. | No other Docker Desktop containment mechanism is established by Task27–Task31 project evidence. | **NOT VERIFIED**; do not assume an internal-network or other Docker change is safe or applicable. |

### Firewall design and verification requirements

**RECOMMENDED — preflight before creation (future separately authorized task):**

1. Rerun live checks from an owner-authorized elevated context: current Wi-Fi alias, assigned address/subnet, active profile, Firewall enabled/default policies, and Docker resource identifiers. Historical values (`192.168.1.3/24`, interface index 28, Public) may be stale.
2. Enumerate both intended rule names and all enabled inbound rules that could match TCP 5432/6379 or broader local-port/protocol filters. Inspect effective policy stores and any centrally managed policy visible to the authorized administrator. Do not infer a rule is absent from an access-denied or suppressed-error result.
3. Confirm cmdlet support for `InterfaceAlias`, `RemoteAddress`, `LocalPort`, `Protocol`, `Direction`, `Action`, and `Profile` on that Windows build. Use the exact live Wi-Fi alias; if exact interface/subnet scoping cannot be applied reliably, stop.
4. Do not duplicate a matching rule. If either requested name already exists with different scope/action, stop for owner review; do not edit/delete it. Record the before-state.
5. Only after owner authorization and clean preflight, create two separate named rules for 5432 and 6379. Keep them inbound-only and do not add outbound or API allow rules in this containment change.
6. Read back each rule’s effective direction, action, protocol, local port, remote-address scope, interface alias, profile, enabled state, and policy source. Recheck Firewall enabled/default policies. Compare Docker container IDs, networks, and volumes before/after using read-only metadata.

**Important packet-path limitation:** a Windows rule scoped to the Wi-Fi interface and `LocalSubnet` may not see Docker Desktop’s published traffic in that form. Docker Desktop may forward/NAT through WSL/Hyper-V or proxy traffic so the observed interface or source address differs. Therefore:

- **NOT RECOMMENDED:** treat `Get-NetFirewallRule` output or an enabled rule as proof of isolation.
- **REQUIRES SEPARATE APPROVAL:** perform a safe TCP-only negative reachability test from another device on the same trusted LAN to ports 5432 and 6379. Do not authenticate, send PostgreSQL/Redis protocol commands, or inspect data. If blocked by policy or unable to test, report `REMOTE REACHABILITY: NOT VERIFIED`.
- A failed connection may also reflect routing/client isolation rather than the Firewall rule. Attribute effectiveness only with an approved test design and relevant evidence.

### Why Docker resources must not be recreated as a shortcut

Task27 recorded protected container IDs, networks, and named volumes. Loopback-only rebinding is not a Firewall-only change; it requires container recreation and necessarily changes container IDs. Volume survival depends on retaining the right project/volume mapping and cannot be assumed. No Compose, Docker, volume, or container action is authorized by this design task.

## 5. Windows elevation issue diagnostic path

Task28B historically found the account was a direct local Administrators member, but the running PowerShell token had the Administrators SID **deny-only**, medium integrity, and `IsInRole(Administrator)=False`. UAC was enabled with a secure-desktop consent prompt. Domain/Entra join was not indicated, but MDM, local Group Policy, or endpoint-management controls were not ruled out.

**RECOMMENDED — owner/admin-supported diagnosis, without weakening UAC:**

1. Stop retrying Firewall enumeration from the existing non-elevated integrated terminal; an existing VS Code process does not become elevated by changing its terminal.
2. The owner or authorized local administrator initiates a fresh, normal Windows elevation workflow from the desktop and records whether the consent UI appeared, was approved, was declined, or was unavailable. Do not use scripts, token manipulation, scheduled tasks, service tricks, or another bypass.
3. If the new process still has a filtered token or Firewall administration remains denied, hand the Task28B report and the observed prompt outcome to the PC’s responsible administrator/support. Ask them to verify account/token elevation, UAC consent policy, applicable local/MDM/group policy, and endpoint controls using their approved management tools.
4. If management is suspected, have the responsible administrator determine it; the reports do not establish that the PC is unmanaged. Do not edit the registry, alter group membership, disable UAC, or weaken security.
5. Resume Firewall preflight only after an authorized elevated context can successfully read the relevant active rules. If not, stop and leave containment **BLOCKED**.

**BLOCKED:** this task did not test an elevated session or try any elevation workflow.

## 6. API LAN exposure design — future only

Task30 source accepts only `127.0.0.1`. Keep that as the default and do not change it until independent database/cache containment, network trust, and owner approval are complete.

**REQUIRES SEPARATE APPROVAL — minimum future source/network design:**

- Add an explicit opt-in mode (for example, a separately reviewed LAN bind mode) rather than silently accepting arbitrary `API_HOST` values.
- Keep loopback as the default. In LAN mode, accept only an exact private address that is currently assigned to the owner-approved Wi-Fi interface; reject `0.0.0.0`, `::`, wildcard/hostname aliases, unassigned addresses, and any public address. Revalidate the interface/address before startup.
- Bind only the API to that exact address and the approved port (historically 3001; recheck in an authorized task). Do not use a wildcard listener.
- Add an API-only inbound allow rule limited to the approved interface and, preferably, the test Android device’s current LAN address; if a subnet is necessary, keep it to the verified local subnet and Public profile as applicable. Never open 5432/6379 to the devices.
- Do not enable this until the PostgreSQL/Redis block behavior has been independently verified and the owner confirms the Wi-Fi is trusted. The historical Public classification is not proof of trust.
- Do not configure router port forwarding, public tunnels, public DNS, or Internet-facing deployment.

**BLOCKED now:** Task30 rejects all host values other than `127.0.0.1`; no LAN opt-in is implemented or authorized here.

## 7. Android manifest and Release safety

Task31 source review found `INTERNET` in `src/debug/AndroidManifest.xml` and `src/profile/AndroidManifest.xml`, but not `src/main/AndroidManifest.xml`. Gradle sets `targetSdk = flutter.targetSdkVersion`; the effective value and merged manifests were not established. No broad cleartext policy was found in source.

**REQUIRES SEPARATE APPROVAL — future build-level verification (not performed):**

- Verify the **Debug merged manifest** includes `android.permission.INTERNET`.
- Verify the **Release merged manifest** includes Internet permission if product networking requires it; do not assume a dependency contributes the permission.
- Resolve and record the effective target SDK used by each variant.
- If HTTP is selected, verify the cleartext policy exists only in Debug and is scoped to the exact approved test endpoint. Keep Release without any unintended cleartext exception.
- Verify the Release merged manifest/resources contain no Debug network-security reference or broad cleartext allowance.
- Verify the diagnostic route remains absent in Release. Source uses `kDebugMode`, but binary-level verification requires a separately authorized build/inspection.
- If HTTPS is selected, verify normal certificate and hostname validation and ensure private debug trust material is not included in Release.

**NOT RUN:** no Android build, manifest merge, artifact inspection, or device test is allowed in this planning task.

## 8. Gated execution sequence

| Gate | Prerequisite and decision | Status / recommendation |
|---|---|---|
| **1 — Host administration** | Owner/authorized administrator resolves the filtered-token problem through normal Windows support. UAC remains enabled; no registry/group/policy workaround. | **BLOCKED** until an authorized elevated context is available. |
| **2 — Database/cache containment** | Inspect existing rules first; separately authorize the two narrow Firewall blocks. Verify exact filters and validate Docker Desktop behavior with an authorized off-device TCP-only test. If the packet path defeats the Firewall rules, stop and request separate approval before considering Docker recreation/loopback rebinding. | **REQUIRES SEPARATE APPROVAL**; reachability **NOT VERIFIED**. |
| **3 — Trusted local network** | Owner explicitly confirms the Wi-Fi is trusted; a separate authorized task rechecks current network profile, interface, and address. Do not rely on historical Public/address data. | **REQUIRES SEPARATE APPROVAL**; current trust **NOT VERIFIED**. |
| **4 — API-only LAN design** | Approve exact API address/port, interface, firewall scope, and explicit source-code opt-in. Preserve loopback default and deny wildcard/public binds. Database/cache containment must already pass. | **BLOCKED** until Gates 1–3 pass. |
| **5 — Android transport** | Choose local HTTPS (preferred for Wi-Fi) or exact-host Debug-only HTTP; verify target SDK and Debug/Release merged manifests and diagnostic Release exclusion. | **REQUIRES SEPARATE APPROVAL**; transport choice unresolved. |
| **6 — One-device test** | Separately authorize the Android Debug build/install and one manually triggered liveness request, after all prior gates. Use the revalidated host address, never physical-device `localhost`. | **BLOCKED** until Gates 1–5 pass. |

A successful liveness response demonstrates only API-process reachability. It does not show PostgreSQL/Redis readiness, authentication, messaging, realtime updates, voice, or general production readiness.

## 9. Risks, assumptions, and unresolved questions

- **NOT VERIFIED:** current Wi-Fi profile, address, subnet, interface alias, trustworthiness, and whether it has changed since Task27.
- **NOT VERIFIED:** current Firewall state/rules, effective centrally managed policy, and whether the previous non-elevated token problem can be resolved through normal support.
- **NOT VERIFIED:** Docker Desktop’s packet path for ports 5432/6379 and whether interface-scoped `LocalSubnet` block rules apply.
- **NOT VERIFIED:** current container identities, port bindings, volumes, networks, or resource state. Task27/28 values are historical only.
- **NOT VERIFIED:** Android emulator/ADB availability, device OS version, effective target SDK, merged manifests, or certificate trust behavior.
- **NOT VERIFIED:** whether the selected LAN host can be named stably for certificate SAN matching; DHCP may change the IP.
- **Owner decision required:** local HTTPS versus a narrowly scoped Debug-only HTTP exception.
- **Owner decision required:** whether to authorize any future Firewall modification, off-device negative TCP test, API LAN opt-in, or Android build/install.
- **Owner decision required:** if Windows Firewall does not contain Docker-published traffic, whether a separately planned Docker loopback rebind is acceptable despite container recreation and identity/data risk.
- **Assumption:** the intended first request remains the existing manual, unauthenticated liveness endpoint only. No account data or message functionality is part of this test.

## 10. Actions NOT performed

- No project source or configuration file was modified; no project file was created except this requested report.
- No Docker commands or Docker operations occurred.
- No API, PostgreSQL, Redis, or other service was started; no listener was opened.
- No HTTP or other network request was made.
- No Firewall, UAC, registry, router, network-profile, IP, or other OS setting was changed.
- No certificates were created, installed, or distributed.
- No builds, manifest merges, installs, ADB commands, emulator starts, or device tests were run.
- No dependencies, SDKs, tools, or certificates were installed or downloaded.
- No `.env` files, secrets, environment values, credentials, private keys, or tokens were read or printed.
- No containers, networks, volumes, repositories, remotes, commits, or CI workflows were created, removed, or altered.

**Final recommendation:** keep API binding at loopback; resolve host administration normally; then separately authorize and verify database/cache containment before considering any API LAN exposure. The physical-device Wi-Fi liveness test remains **BLOCKED**.
