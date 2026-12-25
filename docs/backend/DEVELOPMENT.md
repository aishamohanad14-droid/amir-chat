# AMIR CHAT Backend Development

## Configuration

Create local environment files from `.env.example` only. The real environment
file must remain outside source control.

Development variables include:

- `NODE_ENV`
- `API_PORT`
- `CORS_ORIGINS`
- `SWAGGER_ENABLED`
- `DATABASE_URL`
- `REDIS_URL`

Production requires explicit database, Redis, CORS, and security configuration.
Production Swagger is not enabled by default.

## Commands

From the repository root:

```powershell
pnpm --filter api build
pnpm --filter api lint
pnpm --filter api test
pnpm --filter api test:e2e
```

## Safety

Tests run under a safety setup that rejects production and unknown database/
Redis targets. Unit/E2E foundation tests use mocks and must not connect to
production or development databases.

No migration, seed, SQL, Docker, or database-changing command is part of
Backend Phase 1A.
