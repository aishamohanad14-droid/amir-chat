# AMIR CHAT Backend API

## Implemented foundation endpoints

| Method | Path             | Behavior                                                                      |
| ------ | ---------------- | ----------------------------------------------------------------------------- |
| `GET`  | `/api`           | Returns the API name.                                                         |
| `GET`  | `/api/health`    | Backward-compatible readiness/dependency status.                              |
| `GET`  | `/api/liveness`  | Confirms the API process is alive and does not depend on PostgreSQL or Redis. |
| `GET`  | `/api/readiness` | Reports PostgreSQL and Redis readiness; returns HTTP 503 when degraded.       |

The health endpoint remains available for compatibility and reports a
degraded status when dependencies are unavailable. It is not an authentication
or product feature.

## Authentication and room discovery

| Method   | Path                 | Access                     | Behavior                    |
| -------- | -------------------- | -------------------------- | --------------------------- |
| `POST`   | `/api/auth/register` | Public, rate-limited       | Creates a standard account. |
| `POST`   | `/api/auth/login`    | Public, rate-limited       | Starts an account session.  |
| `POST`   | `/api/auth/refresh`  | Refresh token, rate-limited| Rotates the session tokens. |
| `GET`    | `/api/auth/me`       | Bearer access token        | Returns the current profile.|
| `DELETE` | `/api/auth/session`  | Bearer access token        | Ends the current session.   |
| `GET`    | `/api/rooms`         | Bearer access token        | Lists live rooms.           |

## Admin endpoints

All `/api/admin/*` routes require a bearer access token and a database-verified
`ADMIN` role. Requests without a valid session receive `401`; authenticated
non-admin users receive `403`. The API repeats the role check before enabling
the transaction-local `app.admin_access` RLS context.

| Method | Path                | Behavior                                              |
| ------ | ------------------- | ----------------------------------------------------- |
| `GET`  | `/api/admin`        | Returns registered-user, room, and live-room counts.  |
| `GET`  | `/api/admin/users`  | Returns at most 100 profiles with role and coin balance; never password data. |
| `GET`  | `/api/admin/rooms`  | Returns at most 100 room records and host profiles.   |

The admin web client keeps access tokens in memory only. Reloading requires a
new sign-in. First-admin promotion is a manual, one-time API bootstrap command
documented in [Development](../DEVELOPMENT.md); registration never grants an
admin role.

## Error envelope

Public errors use:

- `statusCode`
- `code`
- `message`
- `correlationId`
- `timestamp`
- `path`
- optional `validationErrors`

Public errors do not include stack traces, SQL text, environment values,
request bodies, cookies, credentials, or token values.

## CORS

CORS uses an exact comma-separated allowlist in `CORS_ORIGINS`. Wildcards,
paths, credentialed wildcard origins, invalid URLs, and the `null` origin are
not allowed. Production requires an explicit allowlist.

## Swagger

Swagger is allowed in development/test when `SWAGGER_ENABLED=true`. It is
disabled in production unless explicitly reviewed and intentionally configured.
The development CORS defaults are the exact local origins
`http://localhost:3000` (Web) and `http://localhost:3002` (Admin).
