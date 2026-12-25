# Roadmap

Items in future phases are planned, not implemented. Phase 1 is limited to the
foundation that exists in the repository.

## Phase 1: foundation (current scope)

- pnpm workspace/Turborepo monorepo and Flutter, Next.js, and NestJS app
  scaffolds.
- PostgreSQL and Redis local Compose services, including health checks and
  persistent volumes.
- Prisma baseline `User` model and initial migration.
- API bootstrap, global validation, exception filter, Swagger setup, and
  PostgreSQL/Redis health checks.
- Structural NestJS modules for product domains. Feature controllers have no
  route handlers and services are placeholders; no business behavior is
  implemented.
- Shared TypeScript packages and OpenAPI-to-Dart generator setup. Runtime
  Swagger and the checked-in `docs/openapi.yaml` remain separate artifacts.
- Framework logging only; no external logging/telemetry service is configured.

No authentication, authorization, social features, payments, wallet actions,
or live voice functionality is included in Phase 1.

## Phase 2: identity (planned)

- Authentication and authorization.
- User profiles.
- Session management.

## Phase 3: social features (planned)

- Relationships, feeds, rooms, and moderation.

## Phase 4: voice (planned)

- LiveKit room provisioning.
- Voice permissions and moderation.
- Socket.IO presence and events.

No Phase 2 or later functionality should be inferred from the configured
dependencies or structural modules.
