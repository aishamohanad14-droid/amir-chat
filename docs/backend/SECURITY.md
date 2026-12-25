# AMIR CHAT Backend Security

## Current security controls

The Backend foundation includes:

- exact CORS allowlist configuration
- startup environment validation
- global whitelist/forbid validation policy
- standardized HTTP error envelopes
- correlation ID validation/generation and response headers
- log allowlisting for HTTP error metadata
- separated liveness and readiness endpoints
- Swagger environment policy
- test environment safety guards

These controls do not implement authentication or authorization.

## Sensitive data

Password values, Authorization headers, cookies, access/refresh tokens, database
URLs, Redis URLs, and request bodies must not be logged or placed in public
error messages.

Unknown internal exceptions return a generic public message. Stack traces are
server-only and must not be placed in API responses.

## Redis and sessions

Redis is not an authentication/session authority. Redis failure does not
authorize a future security operation. Redis-dependent security controls must
fail closed.

## Authentication status

Authentication, registration, password recovery, MFA, roles, sessions,
refresh-token rotation, and legacy account claims are not implemented.

Approved security decisions remain documentation-only until separately
approved implementation phases provide schema, dependencies, and test evidence.
