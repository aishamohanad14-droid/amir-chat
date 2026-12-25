# Security

This document distinguishes current development configuration from controls
that still need implementation or production review.

## Environment files and credentials

`.gitignore` excludes `.env` and `.env.*` while allowing `.env.example`.
Example values are for local development; the Compose PostgreSQL password is
plain text and is a known local-only credential. Do not reuse it in shared or
production environments. Keep actual credentials out of source, logs, and
screenshots.

The environment template includes placeholder JWT and LiveKit variables, but
Phase 1 does not implement JWT authentication or connect to a LiveKit service.
The template's presence does not mean those credentials are configured.

## Current application controls

- NestJS configures CORS from `CORS_ORIGINS`, defaulting to local web and admin
  origins. This is a browser-origin policy, not authentication; the variable
  is read by the API but is not currently listed in `.env.example`.
- A global `ValidationPipe` is configured with `whitelist`,
  `forbidNonWhitelisted`, and `transform`.
- The exception filter uses the Nest logger. It logs HTTP exception responses
  and logs the stack for unhandled exceptions; no redaction, centralized
  retention, or external logging policy is configured.
- Swagger advertises bearer-auth metadata, but there are no implemented
  authentication/authorization guards or protected business endpoints.

## Not implemented / production requirements

There is no application authentication or authorization, rate limiting,
security-header middleware, payment protection, or production secrets
management configured in this phase. Before public deployment, review and
implement these controls, replace all local credentials, restrict network
access, and define logging redaction and retention policies.

LiveKit, email/SMS, and other third-party integrations are not assumed to be
available. Their credentials and account requirements must be provided and
reviewed before integration testing.
