# Architecture

AMIR CHAT is a pnpm/Turborepo monorepo. Flutter/Dart is the only mobile
technology; Expo and React Native are not used. Web and admin are separate
Next.js applications.

## Applications and configured dependencies

- **Mobile:** Flutter app with Riverpod, GoRouter, Dio, Socket.IO client, and
  LiveKit Flutter. Authenticated room pages load server seat state, connect to
  LiveKit, and retain an explicitly labeled local preview when the API room is
  unavailable.
- **Web:** Next.js/React app with Tailwind CSS, TanStack Query, LiveKit client,
  Socket.IO client, and a shared API client. Authenticated live-room controls
  obtain scoped voice tokens from the API.
- **Admin:** Independent Next.js app with Tailwind CSS, Recharts, and shared
  package dependencies. Authorization is not implemented.
- **API:** NestJS app with Prisma/PostgreSQL and Redis services, Swagger setup,
  global validation, exception filtering, health checks, authenticated room
  seat APIs, a `/rooms` Socket.IO namespace, and scoped LiveKit token issuance.
- **Infrastructure:** `infrastructure/docker/compose.yaml` configures local
  PostgreSQL and Redis containers with persistent volumes and health checks,
  plus a development-mode LiveKit server on TCP 7880/7881 and UDP 7882.

## Boundaries

The UI/data-access separation is an architectural convention, not a
machine-enforced boundary. Shared TypeScript contracts and the TypeScript API
client are in `packages/shared-types` and `packages/api-client`; Flutter does
not import TypeScript and uses API contracts instead. Design tokens are in
`packages/design-tokens`.

The API includes authenticated account, room, messaging, wallet, and
administration flows. Some game, social, and moderation features remain
scaffolded; consult [API.md](API.md) for implemented endpoints and limitations.

## Contracts and runtime behavior

The OpenAPI-to-Dart generator is configured by
`infrastructure/scripts/generate-flutter-api.ps1`; `docs/openapi.yaml` is its
input and currently documents the health endpoint. The script can generate a
Dart Dio client, but generated client code is not currently present or
integrated into the Flutter app (the app has a separate Dio client foundation).
Runtime Swagger is generated from NestJS controller metadata at `/docs`. The
two contract artifacts are separate and require manual consistency review; no
contract-diff CI check is configured.

The API health handler checks PostgreSQL with `SELECT 1` and Redis with `PING`.
Nest's framework logger is used for startup and exception/dependency messages;
there is no configured external logging, tracing, or log-retention service.

## Voice authorization boundary

The API creates 60-second LiveKit grants. Only an authenticated user occupying
an unmuted seat receives microphone publishing permission; listeners receive
subscribe-only grants. Seat uniqueness is enforced by database constraints,
room-scoped transactions, and RLS. Seat/mute/ban changes revoke connected
participants before committing. Local development uses the non-production
`devkey`/`secret` pair; production must use secret-managed credentials, TLS,
and network-reachable UDP media ports. The local Compose configuration is not
a production deployment profile.
