# B0 Task 37 — Debug-Only Local HTTP Policy Implementation Report

**Assessment date:** 2026-12-09
**Mode:** Carefully scoped source implementation
**Final status:** **PASS WITH LIMITATIONS**
**Runtime/merged-manifest verification:** **NOT RUN**

## 1. Executive result

Implemented the smallest source-level Android network-security change for the standard Android Emulator liveness URL:

`http://10.0.2.2:3001`

The change consists of:

1. A Debug-only network-security XML resource that denies cleartext globally and permits it only for the exact host `10.0.2.2` with subdomains disabled.
2. A reference to that resource only from `app/src/debug/AndroidManifest.xml`.

No API source, Flutter URL, Main manifest, Profile manifest, Gradle build type, or Release configuration was changed.

The API validator and listener source remain loopback-only. This source edit does not prove that Android accepts the emulator HTTP request; effective SDK, merged manifests, Debug build behavior, and connectivity remain unverified until separately authorized.

## 2. Files inspected

### Android manifests and Gradle

- `apps/mobile/android/app/src/main/AndroidManifest.xml`
- `apps/mobile/android/app/src/debug/AndroidManifest.xml`
- `apps/mobile/android/app/src/profile/AndroidManifest.xml`
- `apps/mobile/android/app/build.gradle.kts`
- `apps/mobile/android/settings.gradle.kts`
- `apps/mobile/android/gradle.properties`

### Flutter API configuration

- `apps/mobile/lib/core/config/app_config.dart`
- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/lib/features/diagnostics/data/api_liveness_probe.dart`
- `apps/mobile/lib/features/diagnostics/presentation/health_diagnostic_page.dart`

### API host implementation

- `apps/api/src/main.ts`
- `apps/api/src/config/environment.validation.ts`

The pre-edit scan found no existing `network_security_config.xml`, `networkSecurityConfig` reference, `usesCleartextTraffic` attribute, or other cleartext-permission setting in the app Android source. No `.env`, credential, token, secret, keystore, password, or Git metadata was inspected.

## 3. Files created or modified

### Created

- `apps/mobile/android/app/src/debug/res/xml/network_security_config.xml`

### Modified

- `apps/mobile/android/app/src/debug/AndroidManifest.xml`

No other source or configuration file was modified.

## 4. Exact security policy implemented

The new XML resource is:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="false" />
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="false">10.0.2.2</domain>
    </domain-config>
</network-security-config>
```

Security properties:

- The base policy denies cleartext traffic.
- Cleartext is overridden only for exact host `10.0.2.2`.
- `includeSubdomains="false"` prevents subdomain allowance.
- No wildcard, IP range, or arbitrary domain is present.
- No custom trust anchor is configured.
- No CA or certificate is pinned or installed.
- No TLS bypass or trust-all handler is introduced.
- The policy does not add HTTPS exceptions or alter normal TLS trust.

The host `10.0.2.2` is the standard Android Emulator alias to the host computer. This policy does not allow the PC’s Wi-Fi address or other LAN addresses.

## 5. Proof that the policy is referenced only by Debug source

`app/src/debug/AndroidManifest.xml` now contains:

```xml
<application
    android:networkSecurityConfig="@xml/network_security_config" />
```

It remains alongside the existing:

`<uses-permission android:name="android.permission.INTERNET"/>`

Scope evidence:

- The resource is located only under `app/src/debug/res/xml/`.
- The manifest reference is located only in `app/src/debug/AndroidManifest.xml`.
- Main source has no `networkSecurityConfig` reference.
- Profile source has no `networkSecurityConfig` reference.
- No flavor-specific manifest or network-security resource was found.
- No Gradle build-type block was changed.

This source placement provides Debug source-set isolation. It is not proof of final merged-manifest or Release artifact behavior until a separately authorized build/manifest inspection.

## 6. Main, Profile, and Release not weakened

Source-level confirmation:

- Main manifest: unchanged and no cleartext attribute or network-security reference was added.
- Profile manifest: unchanged and no network-security reference was added.
- Release build type: unchanged; no `usesCleartextTraffic=true` or network-security reference was added.
- No global Android Manifest attribute was introduced.
- No custom trust anchors or trust-all behavior was introduced.
- No API, TLS, Dio, or certificate-validation setting was changed.

Release and merged manifest behavior remain **NOT VERIFIED**. The source placement is intended to isolate the policy to Debug, but an artifact/build inspection is required for proof.

## 7. API binding remains loopback-only

No API file was changed.

The existing API behavior remains:

- Default and validated host: `127.0.0.1`
- Non-loopback, wildcard, localhost-alias, LAN, and arbitrary host values remain rejected.
- `main.ts` passes the validated host to `app.listen(port, host)`.
- No LAN or wildcard API listener configuration was introduced.

The intended emulator route is separate from the API listener:

- API listens on Windows loopback `127.0.0.1:3001`.
- Standard emulator reaches Windows-host loopback through `10.0.2.2:3001`.
- The emulator is not granted a LAN API endpoint.

## 8. Source-level validation performed

- Reinspected Main, Debug, Profile manifests and Android app Gradle configuration.
- Reinspected Flutter `AppConfig` and liveness implementation.
- Reinspected API host parser and listener binding.
- Confirmed there was no pre-existing network-security configuration.
- Confirmed no Git metadata was present; no working-tree diff could be compared through Git.
- Inspected the complete XML resource after creation.
- Inspected the complete Debug manifest after modification.
- Searched Android XML source for `networkSecurityConfig`, `usesCleartextTraffic`, `cleartextTrafficPermitted`, `10.0.2.2`, and `includeSubdomains`.
- Confirmed the only network-security reference and cleartext-permitted host match are in Debug source.
- Confirmed no wildcard or IP range appears in the policy.
- Confirmed no custom trust anchor or trust-bypass setting appears.

No source content outside the two intended Android files was changed.

## 9. Checks not performed and why

Not performed under this task:

- Gradle, Flutter, or Android build.
- Dependency resolution or manifest merging.
- Emulator launch.
- ADB, USB pairing, or reverse forwarding.
- API startup or HTTP request.
- Docker, PostgreSQL, or Redis operation.
- Network scan or listener verification.
- Firewall, Windows, router, or device change.
- Secret or `.env` inspection.
- Git repository initialization or diff review.
- Release artifact or APK/AAB inspection.

These are excluded by the strict source-only boundary and because some require dependencies, runtime services, or devices.

## 10. Deviations or blockers

No material source discrepancy was found.

Known blockers/limitations:

- Android’s final acceptance of the emulator HTTP request is **NOT VERIFIED**.
- Effective Android target SDK is **NOT VERIFIED**.
- Merged Debug manifest behavior is **NOT VERIFIED**.
- Merged Release behavior is **NOT VERIFIED**.
- Emulator availability and `10.0.2.2` routing are **NOT VERIFIED**.
- A standard Android Emulator may accept the exact IP policy differently than a hostname policy; the source resource expresses exact-host cleartext allowance, but only an authorized build/device test can verify effective behavior.
- No USB policy was added. `127.0.0.1` cleartext remains outside this task.

## 11. Boundary confirmation

- No API or Flutter file was modified.
- No default API URL was changed.
- No API port or host validator was changed.
- No LAN or wildcard host was introduced.
- No authentication, messaging, WebSocket, voice, database, or other application feature was implemented.
- No Release cleartext exception was introduced.
- No service or listener was started.
- No network request or build was run.

**Final status: PASS WITH LIMITATIONS.** The source implementation is complete and narrow, but it is not proof of runtime success or merged-manifest safety. B0 is not complete, and Task 38 is not started.
