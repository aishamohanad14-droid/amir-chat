# Development

Run JavaScript commands from the repository root unless a step changes
directory. The root package pins pnpm `9.15.9`; its `build`, `lint`, and `test`
scripts run matching Turborepo tasks for JavaScript workspace packages and do
not run Flutter checks.

## Environment and dependencies

In PowerShell, create the root and API environment files if absent:

```powershell
if (-not (Test-Path .env)) {
  Copy-Item .env.example .env
}
if (-not (Test-Path apps/api/.env)) {
  Copy-Item .env.example apps/api/.env
}
pnpm install --frozen-lockfile
docker compose --project-directory . -f infrastructure/docker/compose.yaml up -d postgres redis livekit
```

The API loads `apps/api/.env` through Nest ConfigModule. Prisma CLI commands
also require `DATABASE_URL` in the current process environment because
`apps/api/prisma.config.ts` reads it directly. Before running Prisma commands
in a terminal, load the value without printing it:

```powershell
$databaseUrlLine = Get-Content apps/api/.env |
  Where-Object { $_ -match '^DATABASE_URL=' } |
  Select-Object -First 1
if (-not $databaseUrlLine) {
  throw 'DATABASE_URL is missing in apps/api/.env'
}
$env:DATABASE_URL = $databaseUrlLine.Substring('DATABASE_URL='.Length).Trim().Trim('"').Trim("'")
```

## Database

With the required `DATABASE_URL` loaded and PostgreSQL running:

```powershell
pnpm --filter api prisma:generate
pnpm --filter api exec prisma migrate status
```

`pnpm --filter api prisma:migrate` applies/creates a development migration and
can change the database. For checked-in migrations, use
`pnpm --filter api exec prisma migrate deploy`; it applies pending migrations
without creating new ones. Prisma CLI's migration status command is read-only.
Set `MIGRATION_DATABASE_URL` in the current PowerShell process to the
schema-owner connection before applying migrations. Keep that credential
separate from the API's `DATABASE_URL` runtime role and do not print or commit
either value.

## Run applications

Use a separate PowerShell terminal for each long-running application:

```powershell
pnpm --filter api start:dev
```

API defaults to port 3001. If occupied, set `$env:API_PORT = "3011"` in that
terminal before starting. Health is at `/api/health`; Swagger UI is at `/docs`.

When the API uses a non-default port, point each client app at that URL in its
own terminal before starting it. Keep the default ports unchanged when the API
is on port 3001.

```powershell
$env:NEXT_PUBLIC_API_URL = "http://localhost:3011"
pnpm --dir apps/web dev
```

Web defaults to port 3000. Use the same environment setting in the separate
Admin terminal:

```powershell
$env:NEXT_PUBLIC_API_URL = "http://localhost:3011"
$env:PORT = "3002"
pnpm --dir apps/admin dev
```

Admin defaults to port 3000 unless `PORT` is set as shown. Web and Admin read
`NEXT_PUBLIC_API_URL`, defaulting to `http://localhost:3001`. These values are
read when the Next.js dev server starts and configure the shared API client's
base URL. Web login/registration and live-room listings use the API. Admin login
and its users, rooms, and overview screens require a database-verified ADMIN
role. Browser access tokens remain in memory and require signing in again after
a reload; use HTTPS and a reviewed cookie/BFF design for non-local deployment.

Local LiveKit listens on `ws://localhost:7880`; TCP 7881 and UDP 7882 carry
WebRTC media. Development credentials are `devkey` / `secret` and must never be
used outside local development. On a physical phone, configure
`LIVEKIT_URL` to a host/LAN address reachable by the device; `adb reverse`
forwards TCP but does not forward the UDP media path.

### Physical-device LAN and hotspot development

The API remains loopback-only by default. For phone access on a trusted local
network, set `API_HOST=0.0.0.0` in `apps/api/.env`; this development-only bind
listens on every host interface. Keep Windows Firewall enabled and limit
inbound rules to `LocalSubnet`. The setup script detects the current default
route's private IPv4 address, updates the API and Compose environment files,
and recreates LiveKit with that address. It preserves the API's existing
LiveKit credentials and only allows LAN mode for `NODE_ENV=development`.
PostgreSQL and Redis are published on loopback only; phones should connect
through the API and LiveKit, not directly to the data services.

```powershell
.\infrastructure\scripts\Set-LanEndpoint.ps1
# Start services and the API together (keep this terminal open):
.\infrastructure\scripts\Start-AmirChatServer.ps1
# Install a per-user logon task for automatic startup after Windows sign-in:
.\infrastructure\scripts\Install-StartupTask.ps1
```

`Set-LanEndpoint.ps1` starts PostgreSQL, Redis, and LiveKit but does not stop an
existing API process. `Start-AmirChatServer.ps1` refuses to start if the API
port is already occupied; stop the existing process first. It runs the built
API output, so rebuild after source changes with `pnpm --filter api build`.
The per-user scheduled task starts after sign-in, retries startup failures, and
appends API output to `logs\server.log`. Docker Desktop must be configured to
start with Windows.
Neither script changes firewall policy. Use only a trusted private network and
development accounts. If Windows Firewall blocks
the phone, create narrowly scoped inbound rules from an elevated PowerShell:

```powershell
New-NetFirewallRule -DisplayName 'AMIR API LocalSubnet' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 3001 -RemoteAddress LocalSubnet -Profile Any
New-NetFirewallRule -DisplayName 'AMIR LiveKit TCP LocalSubnet' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 7880,7881 -RemoteAddress LocalSubnet -Profile Any
New-NetFirewallRule -DisplayName 'AMIR LiveKit UDP LocalSubnet' -Direction Inbound -Action Allow -Protocol UDP -LocalPort 7882 -RemoteAddress LocalSubnet -Profile Any
```

These rules permit LAN devices only and do not configure router port forwarding.
`LIVEKIT_NODE_IP` is the media server's advertised address; UDP 7882 must be
reachable from each phone for LAN voice. Android debug builds permit cleartext
HTTP/WS for local development; release builds do not inherit that debug policy.

The mobile Settings page can test and save an API URL such as
`http://192.168.1.16:3001` in secure storage. After changing networks, run the
script, restart the API, enter its printed LAN URL in Settings, and restart the
app so existing HTTP and Socket.IO clients use the new endpoint.

A Cloudflare Quick Tunnel to port 3001 can expose the API's HTTP/WebSocket
endpoints, but it does not proxy LiveKit's UDP media path. Google STUN can help
discover a network route but is not a media relay. Internet voice requires a
publicly reachable LiveKit media endpoint with the necessary UDP/TCP ports, or
a managed LiveKit/TURN service; a free HTTP tunnel alone cannot provide
cross-network audio.

### Public API tunnel and LiveKit Cloud

Cloudflare Quick Tunnels provide a temporary HTTPS/WSS address for the API;
LiveKit Cloud supplies the separate WebRTC signaling and media service. The
Cloudflare tunnel does not carry LiveKit audio. Availability, quotas, signup
requirements, and prices for LiveKit Cloud can change; check the provider's
current plan before relying on a free allowance.

1. Create a LiveKit Cloud project and copy its WebSocket URL, API key, and API
   secret. Keep the secret only in `apps/api/.env`; never put it in Flutter,
   `.env.example`, or a checked-in file.
2. In `apps/api/.env`, set:

   ```dotenv
   API_HOST=127.0.0.1
   LIVEKIT_URL=wss://your-project.livekit.cloud
   LIVEKIT_API_KEY=your-cloud-api-key
   LIVEKIT_API_SECRET=your-cloud-api-secret
   TRUST_LOCAL_PROXY=true
   ```

   Keep the URL and credentials from the same LiveKit Cloud project. The API
   voice-token endpoint already accepts both `ws://` and `wss://` and returns
   the configured URL to Flutter.

3. Restart the API so it loads the new environment. In another PowerShell:

   ```powershell
   .\infrastructure\scripts\Start-FreePublicTunnel.ps1
   ```

   If `cloudflared` is missing, install it with
   `winget install --id Cloudflare.cloudflared`, open a new terminal, and run
   the script again. Copy the printed `https://<random-name>.trycloudflare.com`
   URL into the mobile Settings server URL and restart the app. HTTPS is
   converted to WSS for the app's Socket.IO connections. Quick Tunnel URLs
   change when the tunnel restarts; update the app setting when that happens.

The tunnel exposes the API, including its authenticated endpoints, to the
public internet. Use development data, keep API secrets private, and stop the
tunnel with Ctrl+C when it is not needed. If a browser-based web client sends
cross-origin requests, add that web page's exact HTTPS origin to
`CORS_ORIGINS` in `apps/api/.env` (comma-separated); never use a wildcard. Native
Flutter clients do not require a browser CORS origin. The Socket.IO gateways
use the same exact-origin policy.

`TRUST_LOCAL_PROXY=true` trusts forwarded client-address headers only when the
TCP peer is loopback, as it is for this script's `127.0.0.1:3001` tunnel target.
It does not trust forwarded headers from direct LAN/WAN connections. Keep the
API bound to loopback for tunnel-only use; do not use a broad `trust proxy`
setting.

To switch back to local LAN voice, restore `LIVEKIT_URL`, `LIVEKIT_API_KEY`,
and `LIVEKIT_API_SECRET` to the local development values, set
`TRUST_LOCAL_PROXY=false`, run `Set-LanEndpoint.ps1`, restart the API, and
select the printed LAN API URL in the app. That script restores the local
LiveKit development key (`devkey` / `secret`); those credentials are not safe
for deployment.

An API tunnel plus LiveKit Cloud can work across Wi-Fi and cellular when the
phone has internet access, but this is not a guarantee of a permanently free
service or of connectivity on networks that block WebRTC. It does not verify
two-phone audio; test with two devices. Do not expose the local Docker LiveKit
development server through the API tunnel.

Build the Android debug app with the same LAN API address:

```powershell
Set-Location apps/mobile
flutter build apk --debug --dart-define="API_BASE_URL=http://192.168.1.16:3001"
```

Mobile login and registration use the API and store access/refresh tokens with
`flutter_secure_storage`; API requests attach the access token automatically
and rotate it after an expired-token response. In Debug builds only, the sign-in
screen offers a quick test account: the app generates random credentials,
registers that account on the configured API once, then stores its credentials
securely for later sign-ins. Use this only against a development API; it creates
a real database account. Creating a room then refreshes the live room list and
opens the room, requests microphone permission, and attempts to join the first
available voice seat.

Google sign-in requires OAuth 2.0 credentials from a Google Cloud project. Set
`GOOGLE_CLIENT_ID` in `apps/api/.env` to the Web application client ID, then
build the mobile app with that same public client ID:

```powershell
Set-Location apps/mobile
flutter build apk --debug `
  --dart-define="API_BASE_URL=http://192.168.1.16:3001" `
  --dart-define="GOOGLE_SERVER_CLIENT_ID=your-web-client-id"
```

Register an Android OAuth client for package `com.amirchat.mobile` and the
debug signing certificate SHA-1 used by this machine. The Android client and
Web client must belong to the same Google Cloud project. For a release build,
register that build's signing certificate as well.

For iOS, also pass `GOOGLE_IOS_CLIENT_ID` and configure the app's iOS URL
scheme with the iOS OAuth client. Do not commit client secrets; the server
verifies the signed Google ID token and issues the AMIR access/refresh session.
If either client ID is missing, the app reports the configuration issue instead
of creating a local-only account.

### First administrator

Create the account through the Web registration screen or the mobile app first.
The schema authenticates by handle and has no email field. To promote the
existing account, set its handle and an explicit confirmation in the API
terminal, then run the one-time bootstrap command:

```powershell
$env:INITIAL_ADMIN_HANDLE = "@your-existing-handle"
$env:ADMIN_BOOTSTRAP_CONFIRM = "YES_CREATE_FIRST_ADMIN"
pnpm --filter api bootstrap:admin
Remove-Item Env:INITIAL_ADMIN_HANDLE, Env:ADMIN_BOOTSTRAP_CONFIRM
```

The script uses the migration-owner connection, an advisory lock, and scoped
RLS context; it refuses test mode, an unknown account, malformed handles, or
any database that already has an administrator. It does not promote users at
registration or during API startup. Once bootstrapped, sign in at
`http://localhost:3002` with that account. The development CORS defaults and
`.env.example` allow exactly `http://localhost:3000` (Web) and
`http://localhost:3002` (Admin); production must set its own exact
`CORS_ORIGINS` list.

For Flutter, use another terminal:

```powershell
Set-Location apps/mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:3011
```

Flutter's API base URL defaults to `http://localhost:3001` and can be overridden
with `--dart-define=API_BASE_URL=...`. For an Android emulator, use the host
bridge instead of localhost:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3011
```

For the default API port, substitute `3001` in the relevant client URL. iOS
builds require macOS and Xcode.

## Scripts and checks

The following application scripts exist in their respective package manifests:

```powershell
pnpm --filter api build
pnpm --filter api lint
pnpm --filter api test
pnpm --filter api test:e2e
pnpm --dir apps/web lint
pnpm --dir apps/web build
pnpm --dir apps/admin lint
pnpm --dir apps/admin build
```

Flutter uses Flutter/Dart commands rather than pnpm scripts:

```powershell
Set-Location apps/mobile
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Flutter voice access is injected through `RoomVoiceTransport`; tests use a fake
transport. The local `livekit_ffi` override skips native library resolution when
the build does not link native assets, so `flutter test --no-pub` needs no
GitHub download. Android/iOS builds that link assets continue to resolve the
matching LiveKit native library.

The workspace has no configured production deployment or external logging
service. LiveKit Cloud credentials are optional and only needed when
configuring the managed service described above.

## Docker Desktop

On Windows, start Docker Desktop before Compose commands. If the Docker daemon
is unavailable, PostgreSQL and Redis cannot be started or health-checked.
