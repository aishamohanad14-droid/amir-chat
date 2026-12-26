# AMIR CHAT

AMIR CHAT is a cross-platform social voice platform foundation. Phase 1 sets up
the Flutter mobile app, Next.js web and admin apps, NestJS API, shared TypeScript
packages, and local PostgreSQL/Redis infrastructure. Product features such as
authentication, messaging, voice rooms, payments, gifts, and games are not
implemented in this phase.

## Android download

The arm64 Android profile build is published on GitHub Releases:

- [Download AMIR CHAT v1.0.0](https://github.com/aishamohanad14-droid/amir-chat/releases/download/v1.0.0/amir-chat-v1.0.0-arm64.apk)

This APK is built for LAN testing and is configured for the development API
endpoint used to build it. It cannot reach that LAN API from a different
network unless the API is exposed on a reachable public endpoint and the APK
is rebuilt with that endpoint.

## Repository structure

```text
apps/
  mobile/          Flutter Android/iOS application
  web/             Next.js customer-facing application
  admin/           Independent Next.js administration application
  api/             NestJS API and Prisma schema
packages/
  shared-types/    Cross-app TypeScript contracts
  api-client/      Shared TypeScript API client
  design-tokens/   Shared UI token definitions
infrastructure/
  docker/          Local PostgreSQL and Redis Compose setup
  scripts/         Developer scripts, including LAN endpoint setup
docs/              Architecture, API, database, security, and development docs
```

Flutter uses Dart packages and generated API code; it does not import TypeScript
packages. The current mobile code is a scaffold, not a finished mobile product.

## Prerequisites

Versions below match the checked-in package manager setup and the environment
used to verify Phase 1:

- Windows, macOS, or Linux.
- Node.js `20.20.2` or newer.
- pnpm `9.15.9` or newer (`packageManager` is pinned to `pnpm@9.15.9`).
- Flutter `3.44.6` or newer and Dart `3.12.2` or newer.
- Android SDK for Android builds. Xcode is required to build/run iOS and is
  available only on macOS.
- Docker Engine/Desktop with the Docker Compose plugin.
- Git.
- Java and network access only when generating the Flutter API client.

The backend and Next.js apps run on Node.js. Do not install Expo or React
Native; mobile is Flutter.

## Local environment setup (PowerShell)

Run commands from the repository root (`amir-chat`):

```powershell
if (-not (Test-Path .env)) {
  Copy-Item .env.example .env
}
if (-not (Test-Path apps/api/.env)) {
  Copy-Item .env.example apps/api/.env
}
```

`.env.example` contains local development placeholders only. Keep `.env` files
private; do not put real service credentials in the repository. The API reads
its environment from `apps/api/.env`. Change local settings there when needed.
Voice-room tokens require matching LiveKit credentials and URL in the API
environment. Use local development credentials only on a trusted dev machine;
see [Development](docs/DEVELOPMENT.md#public-api-tunnel-and-livekit-cloud) for
the optional LiveKit Cloud configuration.

## Install dependencies and start infrastructure

```powershell
pnpm install --frozen-lockfile
docker compose --project-directory . -f infrastructure/docker/compose.yaml up -d postgres redis
docker compose --project-directory . -f infrastructure/docker/compose.yaml ps
```

Compose exposes PostgreSQL at `localhost:5432` and Redis at `localhost:6379`,
with persistent named volumes and health checks. Docker Desktop/Engine must be
running first.

## Prisma

After creating `apps/api/.env` and starting PostgreSQL:

```powershell
$databaseUrlLine = Get-Content apps/api/.env |
  Where-Object { $_ -match '^DATABASE_URL=' } |
  Select-Object -First 1
if (-not $databaseUrlLine) {
  throw 'DATABASE_URL is missing in apps/api/.env'
}
$env:DATABASE_URL = $databaseUrlLine.Substring('DATABASE_URL='.Length).Trim().Trim('"').Trim("'")
pnpm --filter api prisma:generate
pnpm --filter api prisma:migrate
pnpm --filter api exec prisma migrate status
```

Prisma's config reads `DATABASE_URL` from the current PowerShell process. The
commands above load it from the private API environment file without printing
its value. Repeat this setup in a new terminal before running Prisma commands.
`prisma:migrate` runs Prisma's development migration command and may prompt for
a migration name when the schema has new changes. The checked-in schema and
migration represent only the initial foundation; they are not a complete
product data model.

## Run the applications

Use a **separate PowerShell terminal for each application**. Start Docker and
complete Prisma setup first.

### API

```powershell
pnpm --filter api start:dev
```

Default API: <http://localhost:3001>. Health: <http://localhost:3001/api/health>.
Swagger UI: <http://localhost:3001/docs>.

If port 3001 is already occupied, set a free port in that terminal before
starting the API, for example:

```powershell
$env:API_PORT = "3011"
pnpm --filter api start:dev
```

### Web

```powershell
pnpm --dir apps/web dev
```

Default URL: <http://localhost:3000>. Set `NEXT_PUBLIC_API_URL` in the web
process environment if the API is not at `http://localhost:3001`.

### Admin

```powershell
$env:PORT = "3002"
pnpm --dir apps/admin dev
```

Default URL: <http://localhost:3002>. Set `NEXT_PUBLIC_API_URL` if the API uses
a non-default port. Permission definitions are types only; authorization is
not implemented.

### Flutter mobile

```powershell
Set-Location apps/mobile
flutter pub get
flutter run
```

Flutter prompts for a connected device. On Windows, use `flutter run -d chrome`
to run the scaffold in Chrome. For an Android emulator, the host computer is
usually reached at `10.0.2.2`, so use:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3001
```

For iOS, use macOS with Xcode and an iOS simulator/device. Physical devices
must use a reachable LAN address rather than `localhost`.
The mobile Settings page can test and save a server URL without rebuilding the
APK. For changing Wi-Fi/hotspot addresses, see
[Physical-device LAN and hotspot development](docs/DEVELOPMENT.md#physical-device-lan-and-hotspot-development).

## Quality checks

Run these from the repository root unless a command changes directory:

```powershell
pnpm install --frozen-lockfile
pnpm --filter api lint
pnpm --filter api build
pnpm --filter api test
pnpm --filter api test:e2e
pnpm --dir apps/web lint
pnpm --dir apps/web build
pnpm --dir apps/admin lint
pnpm --dir apps/admin build
```

Flutter checks:

```powershell
Set-Location apps/mobile
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Prisma and Compose checks:

```powershell
Set-Location apps/api
$databaseUrlLine = Get-Content .env |
  Where-Object { $_ -match '^DATABASE_URL=' } |
  Select-Object -First 1
if (-not $databaseUrlLine) {
  throw 'DATABASE_URL is missing in apps/api/.env'
}
$env:DATABASE_URL = $databaseUrlLine.Substring('DATABASE_URL='.Length).Trim().Trim('"').Trim("'")
pnpm exec prisma validate
pnpm exec prisma generate
pnpm exec prisma migrate status
Set-Location ../..
docker compose --project-directory . -f infrastructure/docker/compose.yaml config
```

The root `pnpm build`, `pnpm lint`, and `pnpm test` scripts run matching
Turborepo tasks for JavaScript workspace packages; they do not run Flutter
checks. Use the explicit commands above when validating a particular app.

## OpenAPI and Dart client

NestJS serves a runtime Swagger document at `/docs`. The checked-in
`docs/openapi.yaml` is the current generator input and documents the foundation
health endpoint. Generate the Flutter client with:

```powershell
powershell -ExecutionPolicy Bypass -File infrastructure/scripts/generate-flutter-api.ps1
```

This requires Java and network access for OpenAPI Generator. The runtime
Swagger document and YAML contract are distinct artifacts; keep them reviewed
for consistency. Generated client code is not committed as a Phase 1 feature.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Database](docs/DATABASE.md)
- [API](docs/API.md)
- [Development](docs/DEVELOPMENT.md)
- [Roadmap](docs/ROADMAP.md)
- [Security](docs/SECURITY.md)
- [OpenAPI contract](docs/openapi.yaml)

## Troubleshooting

- **Docker commands cannot connect:** start Docker Desktop/Engine, then retry
  `docker compose ...`; verify with `docker compose ... ps`.
- **PostgreSQL connection refused:** ensure the Postgres container is healthy,
  port 5432 is free, and `DATABASE_URL` in `apps/api/.env` targets the local
  database. Check with
  `docker exec amir-chat-postgres-1 pg_isready -U amir -d amir_chat`.
- **Redis unavailable/degraded health:** verify the Redis container and port
  6379 with `docker exec amir-chat-redis-1 redis-cli ping`.
- **Prisma cannot find `DATABASE_URL`:** ensure `apps/api/.env` exists; Prisma
  CLI is run with `apps/api` as its working package.
- **Port already in use:** choose an unused `API_PORT` for API or `PORT` for
  Next.js in that terminal. Update `NEXT_PUBLIC_API_URL` and Flutter's
  `API_BASE_URL` when changing the API port.
- **Android emulator cannot reach API:** use
  `http://10.0.2.2:3001` as the `API_BASE_URL`, not `localhost`.
- **iOS build unavailable:** iOS builds require macOS, Xcode, and accepted
  Xcode license/platform components.
- **Dart client generation fails:** verify Java and Node.js/npx are available
  and that the machine can download the configured OpenAPI Generator version.
