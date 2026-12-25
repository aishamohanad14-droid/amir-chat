# Task25 — Free Staging Environment Feasibility for 20 Testers

**Assessment date:** 2026-12-09  
**Mode:** Read-only assessment and planning  
**Overall assessment:** PASS WITH LIMITATIONS  
**20-tester deployment readiness:** BLOCKED  
**B0 status:** BLOCKED / NOT RUN

## 1. Executive summary

The project is **not ready to host invited testers** on a free or paid staging stack. The current repository contains application foundations, not a working social/chat product: the API exposes greeting and health endpoints; auth, admin, upload, and other feature controllers/services are placeholders; the database has one basic `User` model; and LiveKit/Socket.IO packages are dependencies without active gateways. Password policy, email verification, account recovery, sessions/refresh-token reuse handling, admin TOTP, and RBAC are not implemented. The upload module has no storage backend. No production API Dockerfile or staging deployment configuration exists. These findings are source/documentation inspections only; no runtime validation was performed.

The B0 PostgreSQL integration gates also remain **BLOCKED**. Staging should not be provisioned or opened to testers until B0 has passing, independently recorded evidence and the authentication/security requirements are implemented and tested.

**Free-tier conclusion:** a free combination can support a short-lived, owner-only demonstration using synthetic data, with voice and uploads disabled. It cannot provide dependable 20-person beta operations:

- Render Free web services sleep after 15 minutes without inbound traffic and can take about a minute to wake. Their local filesystem is ephemeral.
- Render Free Postgres is limited to 1 GB, expires after 30 days, and has no backups or managed pooling.
- Supabase Free has a 500 MB database, pauses after one week of inactivity, and has no automatic backups.
- Render Free Key Value loses all data on restart; Redis-compatible free tiers also have quotas and service-level limits that must not undermine fail-closed rate limiting.

For an eventual 20-tester beta, the lowest operational-risk candidate is a **single-region, paid managed stack**: NestJS API, managed PostgreSQL, and authenticated Redis-compatible Key Value on the same provider/private network; a separate HTTPS email API; no public admin app, media upload, or voice feature until each is ready. Current Render list prices produce a **$54/month planning candidate** (1 CPU/2 GB API $25 + <1 CPU/1 GB Postgres $19 + 256 MB Key Value $10), plus database storage, bandwidth/build usage, domain, and email/domain costs. This is a planning price, not a capacity guarantee. A higher-headroom set is about **$85/month** (2 GB API $25 + 2 GB Postgres $40 + 1 GB Key Value $20), plus storage/usage. Validate capacity and backup restoration before inviting anyone.

If budget must remain zero, limit use to owner-only synthetic validation and do not call it a beta. Do not weaken password, email, session, MFA, RBAC, TLS, or Redis fail-closed behavior to fit free services.

## 2. Verified project architecture and feature readiness

Status terminology:

- **IMPLEMENTED — SOURCE VERIFIED:** configuration/code exists; this assessment did not run it.
- **PARTIAL / NOT RUNTIME VERIFIED:** some foundation exists, but behavior or deployment is unverified.
- **PLANNED — NOT IMPLEMENTED:** named in roadmap/requirements but no product implementation was found.
- **NOT REQUIRED FOR FIRST NARROW BETA:** may be excluded only if the owner explicitly approves a non-voice/non-media scope.

| Area | Local evidence | Status |
|---|---|---|
| Mobile | `apps/mobile/pubspec.yaml` is a Flutter app with Riverpod, GoRouter, Dio, Socket.IO client, and LiveKit Flutter dependencies. Architecture docs say no product flows/live voice are implemented. | Foundation implemented; product flows **PLANNED / NOT IMPLEMENTED**. |
| Web and Admin | Separate Next.js applications exist. Project architecture states admin authorization is not implemented. | Scaffolds only; admin must not be publicly exposed. |
| NestJS API | Root/health/liveness/readiness handlers, global validation, exception filtering, CORS policy, Swagger setup, and dependency health checks exist. Feature modules are registered but their controllers/services are placeholders. | Foundation implemented; **not runtime verified**. |
| PostgreSQL / Prisma | PostgreSQL and Prisma are configured. Current schema contains only `User(id, handle, displayName, createdAt, updatedAt)` and an initial migration. No auth, session, message, room, or media models exist. | Minimal baseline implemented; B0 migration/integration gates remain **BLOCKED / NOT RUN**. |
| Redis | `RedisService` connects using `ioredis`; the API health/readiness code pings Redis. No feature service currently consumes Redis for rate limits or sessions. The service logs a warning on connection failure; readiness reports degraded/503, while liveness can remain healthy. | Health foundation implemented; security-operation behavior **NOT VERIFIED** because those operations do not exist. |
| Authentication/password policy | `AuthController` and `AuthService` are empty. No signup/login handlers, password hashing/policy, or 15-character minimum implementation was found. | **PLANNED — NOT IMPLEMENTED**. |
| Email verification/recovery | No email sender/provider or verification/recovery handlers were found. | **PLANNED — NOT IMPLEMENTED**. |
| Sessions and refresh tokens | No session model, refresh rotation, revocation, or token reuse detection was found. | **PLANNED — NOT IMPLEMENTED**. |
| Admin security | `AdminController` and `AdminService` are empty; no TOTP MFA, recovery codes, role guards, or admin authorization was found. | **PLANNED — NOT IMPLEMENTED**; no public admin deployment. |
| Socket.IO / LiveKit | Client/server dependencies and package references exist. Architecture docs state there is no active Socket.IO gateway or LiveKit integration/room provisioning. | **PLANNED — NOT IMPLEMENTED**; exclude voice from first beta unless separately implemented and tested. |
| Uploads/media | Upload controller/service are empty; no object-storage adapter, signed upload flow, media validation, or storage policy was found. | **PLANNED — NOT IMPLEMENTED**; keep uploads disabled. |
| Deployment | `infrastructure/docker/compose.yaml` is local PostgreSQL/Redis infrastructure. `apps/api/Dockerfile.integration-test` is test-only. No production API Dockerfile or cloud staging service definition was found. | **NOT READY** for staging deployment. |
| Logging/operations | Nest framework logging and health endpoints exist. Architecture docs report no external log retention, tracing, or monitoring service. | Partial foundation; operations readiness **NOT VERIFIED**. |

Production configuration validation requires `DATABASE_URL`, `REDIS_URL`, and exact `CORS_ORIGINS`, rejects wildcard origins, and disables Swagger in production. It accepts both `redis://` and `rediss://`; it does not itself require TLS for Redis or database connections. The API reads `API_PORT` (default 3001), not the hosting platform’s `PORT`; a Render deployment must configure the platform port to match or a future code change must add the appropriate `PORT` mapping.

The application currently does not implement any tester-facing account or social flow. A successful health check would prove dependency reachability only, not beta readiness.

## 3. Hosting option comparison

Current provider documentation was checked on 2026-12-09. Limits and prices can change; recheck immediately before a future implementation task. No account was created, connected, or inspected.

### A. Render

**Technical fit**

- Render supports Docker web services, custom domains, managed TLS, environment variables/secrets, and same-region private networking. The existing integration-test Dockerfile is not a production API image; the project needs a separate production build/start configuration.
- Render web services accept inbound WebSocket connections. Render does not impose a maximum WebSocket duration, but instance shutdowns, network issues, and maintenance can interrupt connections; clients need keepalive/reconnect behavior. Neither gateway nor reconnect behavior exists yet.
- Free web services are 0.1 CPU / 512 MB RAM, sleep after 15 minutes without inbound traffic (including WebSocket messages), and take about a minute to wake. Their filesystem is ephemeral and cannot use persistent disks. Free instances may restart; they cannot receive private-network traffic, although they can initiate private connections to same-region datastores.
- The Hobby workspace includes 5 GB monthly outbound bandwidth. Public egress above the included amount is currently $0.15/GB; with a payment method, overages are billed, and without one services can be spun down. Free services also share 750 free instance-hours per workspace/month; exhausting the amount suspends free services until the next month.
- Free web services cannot send SMTP over ports 25, 465, or 587. Use an approved HTTPS email API if outbound API traffic is permitted; check the provider’s traffic policy and domain configuration.
- Render stores environment variables/secrets in its service configuration. This is suitable for external credentials only after role/access, logging, and secret-rotation procedures are agreed. Never commit or bake `.env` into an image.

**PostgreSQL**

- Free plan: 256 MB RAM, 100 connections, 1 GB storage, one active free database per workspace, expires 30 days after creation, then a 14-day upgrade grace period before deletion.
- Free Postgres has no backups and no managed connection pooling; maintenance/restarts can cause temporary unavailability.
- Paid Postgres starts at $6/month for <1 CPU / 256 MB RAM; the $19/month plan provides <1 CPU / 1 GB RAM; the $40/month plan provides 1 CPU / 2 GB RAM. The listed connection limit is 100 on these tiers. Storage is charged separately (currently listed as $0.30/GB/month; verify minimum/provisioning at purchase).
- Paid databases support PITR and logical exports. Render’s docs list 3-day recovery history for Hobby and 7 days for Pro or higher; free databases have no provider backups. A restore creates a new database to validate before cutover.
- Integrated PgBouncer pooling is available on paid databases, not Free. It operates in transaction mode; test Prisma/driver behavior before enabling it.

**Redis-compatible Key Value**

- New Render Key Value instances use Valkey 8, generally Redis-client compatible. `ioredis` can use Redis-compatible URLs, but application integration is not implemented/tested.
- Free: 25 MB RAM and 50 connections per current pricing page; no disk persistence. All data is lost on restart or upgrade, and maintenance/restarts are possible.
- Paid: starts at $10/month for 256 MB RAM / 256 MB storage / 200 connections; disk-backed persistence is enabled by default on paid instances. A 1 GB plan is listed at $20/month with 2.5 GB storage / 250 connections.
- Services in the same region can use private URLs. Internal authentication is optional and disabled by default; external URLs require authentication, and external access can be IP-allowlisted. Enable internal auth and keep external access disabled where possible.
- Free Key Value is unsuitable for security-critical rate-limit state because a restart clears counters. Paid persistence does not itself establish HA/SLA or prove fail-closed application behavior.

### B. Supabase

- Supabase supports managed PostgreSQL and has an official Prisma guide. Current Free plan documentation lists a shared Nano instance with up to 0.5 GB RAM, 500 MB database size, 60 direct database connections, 200 pooler clients, and default pool size 15. Free projects pause after one week of inactivity; Free plan allows two active projects.
- Free plan includes 5 GB egress, 5 GB cached egress, 1 GB Storage, and a 50 MB maximum upload size. It has no automatic database backups. Supabase recommends that free users regularly export database backups and maintain off-site copies. Database backups do not include Storage objects.
- Pro starts at $25/month. The pricing page describes $10/month compute credits covering a Micro instance and says one database-only Pro project on Micro totals $25/month before usage beyond included quotas. Pro includes daily database backups for 7 days, 8 GB database disk per project on the pricing page, and higher egress/storage quotas. Confirm current disk/compute billing in the dashboard before purchase; the compute guide’s recommended database size for Micro is not identical to the pricing page’s included-disk figure.
- Supabase supports direct, session-pooler, and transaction-pooler access. A persistent NestJS service should use direct connectivity where its network supports the required IP version, or session pooling where needed. Transaction mode does not support prepared statements; do not select it for Prisma without validating the adapter configuration. Run migrations over direct/session-mode connectivity.
- Supabase network restrictions can allowlist IP ranges for Postgres and its pooler. They do not apply to HTTPS APIs such as Storage/Auth. Cross-provider Render-to-Supabase private networking and stable egress allowlisting are **NOT VERIFIED**; use TLS and confirm allowed egress before choosing this split-provider topology.
- Supabase’s Prisma guide demonstrates a broad Prisma role with `BYPASSRLS` and `CREATEDB` and grants it to `postgres`. **Do not copy that example for AMIR CHAT’s runtime role.** Preserve a distinct migration/bootstrap identity and a restricted runtime application role. Validate Prisma migrations under the intended staged privilege design without granting runtime superuser, database creation, or bypass-RLS permissions.
- If Supabase is used only as PostgreSQL for Prisma, its docs say the Data API can be disabled. If Storage is used, review which APIs/policies are still required and do not expose service-role keys to mobile/web clients.

### C. Redis hosting

Redis is not currently used for rate limiting, sessions, or product caching. Any hosted Redis choice is therefore future architecture, not a drop-in currently validated service.

| Provider/tier | Documented limits and security | Fit for fail-closed rate limiting |
|---|---|---|
| Render Free Key Value | Valkey 8; 25 MB RAM / 50 connections from current pricing; in-memory only, loses all state on restart. | **NO** for security-critical counters. |
| Render paid Key Value | Starts $10/month, 256 MB RAM/storage, 200 connections; disk persistence enabled. Same-region private network; internal authentication can be enabled. | Possible candidate after testing `rediss`/network mode, eviction/capacity behavior, restart behavior, and application fail-closed handling. |
| Upstash Free | Current docs list 250 MB, 500K commands/month, 10 GB monthly bandwidth, 10,000 commands/sec, one database, 10 MB max request, and 100 MB max record. TLS is supported. Provider docs say eviction is disabled by default and writes fail at capacity; optional eviction can remove TTL keys and, if needed, non-TTL keys. | Potential prototype only. No account-specific connection limit or free-tier SLA/backup guarantee was verified. Do not enable eviction for security counters; reject protected operations on any Redis error or quota exhaustion. |
| Upstash Fixed | $10/month for 250 MB, 50 GB/month, unlimited commands within plan throughput; $20/month for 1 GB. Prod Pack is currently listed as an additional $200/database/month for HA, encryption at rest, monitoring, and SLA. | More predictable command cost, but verify whether its durability/availability level meets policy. |
| Upstash PAYG | $0.20 per 100K commands; current docs list $0.25/GB storage, 200 GB bandwidth included then $0.03/GB, with a configurable per-database budget. | Usage-based costs can be capped, but budget exhaustion throttles/rate-limits the database; treat all write errors as denial for required security operations. |

TLS examples are available in Upstash docs. The current API validation permits both `redis://` and `rediss://`, so deployment policy must explicitly require TLS for public/external Redis endpoints. Exact connection limits, free-tier persistence/backup guarantees, and operational SLA for the candidate Redis plan remain **UNKNOWN** unless verified from the selected plan.

**Fail-closed requirement:** do not fall back to local memory or allow an operation when Redis-backed rate limiting is unavailable. Use bounded retries/timeouts, surface dependency failures, and return a safe denial for protected actions. Keep security counters separate from evictable cache data or configure a non-evicting policy and monitor memory/command budgets. The current project has no such business operation to verify.

### D. Other low-cost option

An owner-managed Linux VPS can run the standard API, PostgreSQL, and Redis-compatible service in Docker Compose without free-tier sleep/expiration limits and can keep all components in one region. It is not free infrastructure: Hetzner’s current official Cost-Optimized page lists a 2-vCPU / 4-GB / 40-GB NVMe CX23 at €5.99/month excluding VAT, but the page marked that product **currently unavailable** when checked. The Regular Performance 2-vCPU / 4-GB / 80-GB option was listed at €16.99/month in NBG1 and also marked currently unavailable. Availability, taxes, backup/storage add-ons, and the final region price must be manually rechecked.

A VPS is lower recurring cost but higher operational responsibility: patching, firewall rules, backups, restore drills, monitoring, TLS, secrets, Postgres upgrades, Redis persistence, and incident response become owner responsibilities. It is not recommended as the first 20-tester host unless an operator is prepared to own those controls. No cloud/VPS account was created.

## 4. 20-user capacity scenarios

These are illustrative planning assumptions, not measurements or performance guarantees. No load test, deployment, or benchmark was run. Actual behavior depends on unimplemented application features, request shapes, media usage, API pool configuration, and provider/network limits.

| Scenario | Assumptions | Estimated API traffic | DB / Redis / realtime implications | Confidence |
|---|---|---|---|---|
| Light | 20 registered testers, about 2 active concurrently, 1 API request/minute per active user for 1 hour/day, 30 days. | ~3,600 requests/month; ~0.03 requests/second while active. | Not 20 DB connections by default: connections are controlled by API pool size. At an illustrative 2–3 Redis commands/request, ~7,200–10,800 commands/month plus auth flows. Up to 2 WebSocket clients only if implemented. | LOW; workload assumptions only. |
| Moderate | 20 registered, about 5 concurrent, 5 requests/minute/user for 2 hours/day, 30 days. | ~90,000 requests/month; ~0.42 requests/second while active. | At 2–3 Redis commands/request, ~180,000–270,000 commands/month plus token/session checks. Up to 5 WebSocket clients if implemented. | LOW. |
| 20-user simultaneous stress | All 20 active together, 5 requests/minute/user for 1 hour/day, 30 days; additionally a burst where all 20 attempt login/refresh together. | ~180,000 requests/month; ~1.67 requests/second averaged across the active hour. The short burst peak must be measured, not inferred from that average. | At 2–3 Redis commands/request, ~360,000–540,000 commands/month; this approaches/exceeds Upstash Free’s 500K monthly cap under the higher assumption. Up to 20 WebSocket sessions if a gateway is implemented. | LOW. |

Additional planning:

- The API’s Prisma adapter is constructed without an explicit connection-pool cap in `apps/api/src/database/prisma.service.ts`. Set and verify a deliberate per-instance pool maximum before deployment; total API replicas × pool size plus migration/admin connections must stay below the provider limit with headroom.
- Supabase Free’s 60 direct connections / 200 pooler clients is not a reason to use 60 application connections. Supabase services consume connections too. Render Postgres tiers listed above have 100 connections, and the Free Render database has no managed pooler.
- Render Free API allocation is 0.1 CPU / 512 MB. That is not a tested fit for NestJS, Prisma, and the planned modules. The 0.5-CPU/512-MB paid option is also unbenchmarked; the $25 1-CPU/2-GB option is the more prudent starting candidate, subject to monitoring.
- Current database schema contains only a small profile-like `User` record. There are no message/media models, so a defensible estimate of future PostgreSQL growth cannot be derived yet.
- Illustrative media arithmetic only: 20 testers × 25 image uploads × 2 MB/file = 1 GB; 20 simultaneous 2 MB uploads = 40 MB burst. A 1 GB storage tier would therefore be consumed by roughly 500 such images, before thumbnails/metadata/replicas. At 2 MB/download, 5 GB egress is roughly 2,500 full downloads before protocol overhead. These are assumptions, not measured application media sizes.
- Email arithmetic: 20 verification messages plus one recovery message each is about 40 messages for a single cycle. Resend Free currently lists 3,000 messages/month but caps at 100/day; resend storms/abuse controls and provider reputation still need testing.
- Do not assume all 20 are online simultaneously in ordinary operation. The stress row deliberately tests that case and burst logins separately.

## 5. Security compatibility assessment

| Requirement | Current state | Staging decision / gate |
|---|---|---|
| PostgreSQL authoritative | PostgreSQL/Prisma is configured; product data model is minimal. | Keep authoritative product records in PostgreSQL. Redis must not be the source of truth. |
| Restricted DB runtime role separate from bootstrap/migration | B0 test uses `b0_bootstrap` and restricted `b0_test_app`; production/staging role setup is not implemented. | Create separate provisioning/migration and runtime credentials. Runtime role receives only required schema/table permissions; never copy Supabase’s broad tutorial role. |
| Password minimum 15 | No auth/password handler found. | Implement and test before registration/invites; do not weaken. |
| Email verification before activation / recovery | No sender or endpoints found. | Implement provider-backed verification and recovery; verify tokens, expiry, resend limits, and anti-enumeration before inviting. |
| Secure sessions / refresh reuse handling | No session/token lifecycle implementation found. | Define browser `HttpOnly`, `Secure`, `SameSite` cookie behavior and native secure storage; implement rotation, revocation, reuse detection, expiry, and logout tests. |
| Admin TOTP MFA and recovery | No admin auth or TOTP found. | Keep admin app/routes private or undeployed until MFA enrollment, recovery controls, and authorization tests pass. |
| RBAC / no public admin endpoints | Admin controller is empty; no guards/role policy found. | Do not expose admin application or endpoints to testers; test deny-by-default authorization before later release. |
| Redis-dependent security fail-closed | Redis health/ping only; no rate-limit or session consumer exists. Redis connection startup failure is logged and the process can start degraded. | Every protected action that requires Redis must fail closed on connection, timeout, quota, and write errors. Never bypass Redis with an in-memory fallback. Test failures explicitly. |
| HTTPS, strict CORS | Production requires an explicit CORS origin list and rejects wildcards. TLS is not configured in application code. | Use provider-managed HTTPS/WSS; set exact production origins. Require encrypted DB/Redis URLs when traffic is external and verify certificates. |
| Secrets | Provider environment-variable stores are available; no deployment exists. | Do not commit `.env`, add credentials to Docker build args, or print values. Use separate staging credentials and rotate after exposure. |
| No real user data during initial tests | No production/test data was used in this assessment. | Use synthetic accounts/content until privacy and data-retention controls are approved. |
| Logging, abuse and incident response | Framework logging/health endpoints exist; external monitoring/log retention is absent. | Add access-controlled logs/metrics, alerts, rate-limit monitoring, owner contact/incident procedure, and retention limits before invitation. |

Health/readiness is useful but not a security gate: current readiness checks PostgreSQL and Redis and returns `503` when dependencies are unavailable; liveness can remain healthy. Redis being unhealthy currently only represents dependency health, not a validated fail-closed feature path.

## 6. PostgreSQL and Redis suitability

### PostgreSQL / Prisma

- Both Render Postgres and Supabase provide standard PostgreSQL connections and can be used by Prisma. Supabase publishes a Prisma setup guide; the project already uses Prisma’s PostgreSQL adapter.
- The project’s current app configuration expects one `DATABASE_URL` and has no migration deployment pipeline or explicit migration-only URL. Future deployment should run `prisma migrate deploy` as a controlled release/pre-deploy step using a separate migration credential; the running API should use a restricted role.
- Use an internal Render URL for same-region Render services where possible. With Supabase plus Render, connections cross providers; require TLS, review the external DB exposure, and only configure IP restrictions if the API provider’s egress range is known/stable.
- Use a connection method compatible with Prisma and the chosen network. For Supabase persistent backends, prefer direct or session mode; avoid transaction mode until prepared-statement behavior is explicitly configured/tested.
- Free database plans are for synthetic proof-of-concept only. They do not meet the desired recovery posture for a tester environment that may hold tester account data.

### Redis-compatible service

- Current use is only connection/health status; no real cache, rate limiter, or session state is implemented.
- `RedisService` accepts `redis://` or `rediss://`, uses one retry per request and disables the offline queue; connection setup failures are logged rather than aborting process startup. This is compatible with a degraded health state, but it does not prove security operations deny access when Redis is unavailable.
- A free service that loses counters on restart, evicts counters under memory pressure, or stops accepting writes at a quota can reset or break rate limits. Preserve fail-closed behavior, set TTLs, bound usage, alert before quota exhaustion, and test the exact selected provider’s restart/full/quota behavior.
- Keep cache eviction and security counters isolated. Do not select `allkeys-*` or a provider eviction policy that can evict non-TTL/security keys. Upstash’s documented optional eviction may eventually evict non-TTL data; leave it disabled for security counters.

## 7. Media and email requirements

### Media

Uploads are **not implemented**. Render web-service local files are ephemeral; do not store user uploads on the API filesystem. A future design should use a private object bucket, store only object keys/metadata in PostgreSQL, authorize each upload/download, issue short-lived signed URLs, impose byte/type/dimension limits, scan or otherwise validate content, support deletion, and set retention/quota limits.

Supabase Storage’s current Free quota is 1 GB with 5 GB egress and 50 MB max file size. Database backups do **not** back up Storage objects. This may support synthetic upload-flow testing, not an unbounded media beta. Exact ongoing storage/egress costs and backup/versioning requirements are **UNKNOWN** until file sizes and expected downloads are agreed.

**First controlled beta recommendation:** keep upload endpoints disabled; enable only after object storage, authorization, privacy, quota, and migration/export procedures pass.

### Email

No email provider is configured. Render Free services cannot send SMTP on 25/465/587. An HTTPS email API can avoid SMTP ports, subject to Render’s outbound usage policies.

Resend’s current official pricing lists Free at $0 for 3,000 transactional emails/month and a 100/day limit; Pro is $20/month for 50,000/month, with listed $0.90 per 1,000-email overage. The official page lists domain authentication features, but no domain or sender identity exists in the project. Verify domain ownership, SPF/DKIM/DMARC, deliverability, abuse controls, data retention, and API-key permissions. Domain purchase/renewal cost is **UNKNOWN**.

An initial 20-user verification/recovery volume should fit the documented free email quota under the illustrative scenario, but that is not proof of deliverability or abuse resilience. Do not use email links as a substitute for MFA/session controls.

## 8. Cost comparison

Prices below are the official listed prices fetched on 2026-12-09. They exclude taxes, domains, optional storage/egress, add-ons, email domains, and unverified account-specific discounts/quotas.

| Option | Current published price / quotas | Suitability and hidden costs |
|---|---|---|
| Free prototype stack | Nominal $0: Render Free API; Supabase Free Postgres (500 MB / 0.5 GB RAM / pause after 1 week / no automatic backups); Upstash Free (250 MB / 500K commands/mo / 10 GB bandwidth); optionally Resend Free (3,000/mo, max 100/day). Supabase Storage Free: 1 GB / 5 GB egress. | Suitable only for owner-only synthetic demonstrations. Cold starts, pause/expiry, no DB backups, quotas, cross-provider networking, and unimplemented security make it unsuitable for a dependable 20-person beta. Domain and overage/paid upgrades may add cost. |
| Render low-cost paid floor | About **$36/month** compute: $7 API (0.5 CPU/512 MB) + $19 Postgres (<1 CPU/1 GB) + $10 Key Value (256 MB). Add Postgres storage (currently $0.30/GB/mo), outbound bandwidth above Hobby’s 5 GB ($0.15/GB public), build usage, domain, and any extra web/admin service. | Same-region private networking and fewer provider boundaries. The 512 MB API plan is unbenchmarked and may be too tight; treat as a cost floor only, not recommended capacity. |
| Render beta planning candidate | About **$54/month** compute: $25 API (1 CPU/2 GB) + $19 Postgres (<1 CPU/1 GB) + $10 Key Value (256 MB). Add Postgres disk/egress/domain/extra services. | Better API memory headroom, paid Postgres recovery options, and persistent paid Key Value. Still one API/DB/KV deployment unless separately scaled; not an SLA or capacity guarantee. |
| Render higher-headroom option | About **$85/month** compute: $25 API (1 CPU/2 GB) + $40 Postgres (1 CPU/2 GB) + $20 Key Value (1 GB). Add storage/usage/other services. | More capacity headroom; still requires restore testing, monitoring, and explicit HA/SLA review. |
| Supabase Pro DB + separate API/Redis | One database-only Pro project on Micro is listed at **$25/month**; $10 compute credit covers the Micro compute. Add API hosting and Redis (e.g. Render paid service and/or Upstash), media, and any overages. | Daily DB backups and no inactivity pause. Cross-provider network exposure/allowlisting and pooled Prisma connection configuration increase setup work. Supabase Auth/Storage are not assumed as app features. |
| Owner-managed Hetzner VPS | Current official page listed €5.99/month excl. VAT for CX23 (2 vCPU/4 GB RAM/40 GB NVMe), but also marked the plan currently unavailable. | Low nominal cost but not managed Postgres/Redis; backups, patching, firewall, TLS, monitoring, and recovery are owner-operated. Availability/pricing must be rechecked. |
| Email | Resend Free $0 within 3,000/month and 100/day; Pro $20/month for 50,000/month. | Domain, reputation, actual account limits, and delivery results remain unknown; email overages and abuse can change cost. |
| Voice / LiveKit | Not included in the estimates. The current LiveKit pricing page shows a $0 Build tier and paid tiers starting at $50/month, but that page is oriented around agent offerings and does not establish a suitable free allowance for this app’s RTC room/media workload. | Verify RTC session minutes, egress, regions, quotas, support, and billing separately. Self-hosting requires public IP/TLS and UDP media connectivity, not just an HTTP/WebSocket service. |

No plan should be purchased until the owner sets a monthly ceiling, approves overage behavior, and confirms provider account policy. Never assume “free” means no suspension, no data loss, or no future charges.

## 9. Recommended staging architecture

### Owner-only internal validation (after implementation work)

- Use synthetic accounts/content only.
- Deploy no admin UI, uploads, wallet/payment, or voice features.
- Use a private test/staging environment with secrets held in provider secret configuration, not `.env` or the image.
- A temporary free stack can be used only for a short technical proof with a disposable database and explicit awareness that it may sleep, pause, restart, or lose data.
- Do not invite testers or store real user data in this stage.

### Later 20-tester controlled beta (conditional)

1. Complete B0 and implement/test the identity/security features first.
2. Prefer one provider/region for API, PostgreSQL, and Redis-compatible Key Value to use private networking and reduce cross-provider exposure. Current list-price candidate: Render paid API (start with 1 CPU/2 GB), paid Postgres (1 GB), and paid Key Value (256 MB), about $54/month plus storage/usage. Confirm current availability, backup plan, key-value persistence/auth, and overage cap.
3. Keep PostgreSQL authoritative. Use separate migration and application credentials; run migrations before switching API traffic.
4. Require internal Redis authentication, use TLS for any external route, and implement fail-closed behavior before enabling Redis-backed rate limits.
5. Use managed TLS/HTTPS/WSS, exact CORS origins, production-only environment variables/secrets, and restricted DB access. Do not expose the admin service.
6. Use a provider-backed HTTPS email API after sender/domain verification. The approximate 20-person mail volume is low under assumptions, but send limits and deliverability must be validated.
7. Leave media uploads disabled until private object storage, signed access, quotas, validation, deletion, and backup/migration behavior are ready.
8. Leave voice/LiveKit disabled until service/network/usage costs and reconnect/room authorization are separately tested.
9. Keep static/admin web hosting optional; if the beta requires either, budget additional services and ensure admin authentication/MFA are implemented before any public exposure.

This recommendation is conditional, not a deployment instruction. It does not claim that Render or any free tier is production-ready.

## 10. Migration strategy to a stronger host

- **Container portability:** create a production API image separate from `Dockerfile.integration-test`. Keep runtime configuration external (`DATABASE_URL`, `REDIS_URL`, `CORS_ORIGINS`, port, email/media credentials); do not bake secrets or provider credentials into the image. Keep the same Node/pnpm lockfile discipline.
- **PostgreSQL:** use standard PostgreSQL and Prisma migrations. Before migration, take a provider-native backup and an independent logical export, record checksums, and rehearse restore into a separate target. Use expand/contract migrations and a dedicated migration role; the app role stays restricted. Freeze writes or use a tested replication/cutover approach, then validate counts/constraints and health.
- **Redis:** keep a standard Redis protocol client and `REDIS_URL` abstraction. Identify which keys are reconstructible cache and which are security state. Do not flush rate-limit/session state without a deliberate security decision. During cutover, pause protected operations or fail closed, move/restore necessary TTL state, verify, then resume.
- **Media:** store provider-neutral object keys and metadata, not provider URLs as the canonical identifier. Copy private objects with checksums and metadata, verify counts, then switch the object-storage adapter/endpoint. Do not assume PostgreSQL backups include media.
- **Domain and HTTPS:** provision and validate the new domain/certificate before switching DNS; reduce TTL ahead of a planned cutover where appropriate. Require HTTPS/WSS, correct CORS origins, and secure cookie settings after domain changes.
- **Sessions/tokens:** rotate database, Redis, email, and signing secrets in a controlled window. Decide whether to invalidate all sessions or maintain a secure migration of session state; do not silently accept old refresh tokens or disable reuse detection. Verify cookie domain/SameSite settings and mobile token storage after the domain changes.
- **Downtime/rollback:** test migration on synthetic data; take and restore a backup; announce a maintenance window; stop writes; snapshot/backup; apply migrations; validate readiness, login/recovery, authorization, and data; switch traffic; monitor. Keep the old environment read-only until acceptance. Roll back traffic only if schema remains backward compatible; otherwise use a forward fix or restore the pre-migration backup.

## 11. Beta safety gates and invitation policy

No testers are invited by this report. Use this sequence in a separately authorized implementation/release plan:

1. **Internal owner-only validation:** B0 is green; staging secrets/configuration are isolated; TLS, CORS, health/readiness, backups, restore, monitoring, and logs have been checked.
2. **Security/authentication verification:** 15-character password minimum; email verification before activation; secure recovery; session lifecycle and refresh reuse detection; administrator TOTP/recovery; RBAC and deny-by-default access; abuse/rate-limit tests including Redis outage/full/quota conditions.
3. **Data isolation/recovery:** synthetic accounts only; confirm app DB role cannot perform bootstrap actions; verify tenant/user isolation; test Postgres and media restore; verify Redis recovery/fail-closed behavior.
4. **Operations readiness:** dashboards/alerts, secret rotation, incident owner/contact, support/issue intake, retention/deletion policy, cost alerts, provider outage plan, and a documented stop/rollback procedure.
5. **Explicit owner approval:** approve the exact feature scope, provider/data processing, budget, tester count, region, privacy notice, and invitation message.
6. **Gradual invitation:** invite a small first cohort, verify account flow and monitoring, then expand toward approximately 20 only if gates remain green.
7. **Feedback:** collect issues through an approved private channel; do not collect unnecessary personal or sensitive content.
8. **Controlled shutdown/migration:** provide notice, export only authorized data, verify backups, revoke access/tokens, rotate credentials, and delete or migrate services only under separate authorization.

If any mandatory auth/security gate is missing, keep the environment owner-only and do not invite testers.

## 12. Risks and unresolved questions

- B0 is still blocked; no real PostgreSQL integration, migrations, role checks, or cleanup result was produced for staging readiness.
- The application has no working authentication, email, session, admin MFA/RBAC, media, or LiveKit behavior; the 20-tester use case cannot currently be exercised.
- No production Docker image/deploy configuration exists. The API currently reads `API_PORT`, not the Render-injected `PORT`; a deployment-specific setting/change and health checks are needed.
- Actual API RAM/CPU, database connections, Redis command count, user request mix, WebSocket lifetime, upload size, and monthly bandwidth are **UNKNOWN**. No benchmark was run.
- Owner budget ceiling, desired uptime/RPO/RTO, location/data-residency requirements, preferred public beta features (voice/media/web/admin), and allowed data processors are **UNKNOWN**.
- Whether a domain is already owned and whether it can be used for HTTPS/email is **UNKNOWN**.
- Provider account eligibility, current plan availability, billing alerts, resource quota, and overage protections are **UNKNOWN**. Hetzner pages marked the example plans unavailable at assessment time.
- Render paid Key Value persistence is documented, but HA/SLA details for the selected plan and behavior under full memory are not established here.
- Upstash free connection limits, backup/durability contract, and plan-specific availability guarantees were not found in the retrieved current documentation and remain **UNKNOWN**.
- Supabase/Render cross-provider network allowlisting and stable egress are **NOT VERIFIED**.
- Voice costs cannot be inferred from package dependencies; LiveKit room minutes, egress, TURN, and client mix are unknown.
- Media storage growth cannot be estimated from the current schema because uploads/message models are absent.
- A free tier is not production-ready and cannot be treated as a durable source of tester data.

## 13. Exact prerequisites for a future implementation task

Before any service is deployed, the owner must separately authorize the selected provider(s), region, source/repository transfer, account connection, resource creation, recurring budget, permitted network egress, domain/DNS, email provider, and data retention.

The implementation task should additionally require:

- B0 PostgreSQL integration gates pass with verified cleanup and image/source provenance.
- Completion and tests for the agreed beta features; omit voice/media/admin only with explicit product-scope approval.
- Production API image/entrypoint and platform-port handling; health/readiness semantics validated on the selected platform.
- A dedicated migration/bootstrap role and restricted runtime role; successful migrations under the intended permissions.
- Explicit Prisma pool maximum and tested connection mode.
- Redis TLS/auth configuration, capacity/eviction choice, quota alerts, and failure-injection proving protected operations fail closed.
- 15-character password rules, email verification/recovery, session/refresh lifecycle/reuse detection, TOTP admin MFA/recovery, and RBAC authorization tests.
- HTTPS/WSS, exact CORS, secret manager configuration, no committed secrets, and a log review proving no secrets are printed.
- Synthetic data, storage quotas, media security/backup plan if uploads are in scope.
- Load test matching the selected light/moderate/20-concurrent assumptions; monitor CPU, memory, DB connections/latency, Redis commands/latency, egress, and error rates.
- Backup/restore drill, alerting, cost cap, incident contact, invitation approval, and rollback/shutdown instructions.

## 14. Actions not performed

**PASS — no prohibited operation occurred.** Only local source/documentation inspection and public authoritative documentation fetches were used. No account was created or connected; no deployment, infrastructure, DNS, email, or secret setup occurred; no source upload or external project transfer occurred; no Git operation, Docker build/pull/run/Compose, database connection, migration, CI/test, real data insertion, tester invitation, purchase, subscription, or project modification occurred. No `.env` or credential contents were read. B0 remains **BLOCKED** and incomplete.

**Final status: PASS WITH LIMITATIONS for this assessment; 20-tester staging readiness BLOCKED.**

## Official documentation consulted

Public documentation retrieved on 2026-12-09; recheck before any implementation because plans and limits change.

- [Render free services and limitations](https://render.com/docs/free)
- [Render pricing](https://render.com/pricing)
- [Render web services](https://render.com/docs/web-services)
- [Render WebSockets](https://render.com/docs/websocket)
- [Render Key Value](https://render.com/docs/key-value)
- [Render Postgres creation and connections](https://render.com/docs/postgresql-creating-connecting)
- [Render Postgres backups and recovery](https://render.com/docs/postgresql-backups)
- [Render Postgres connection pooling](https://render.com/docs/postgresql-connection-pooling)
- [Render environment variables and secrets](https://render.com/docs/configure-environment-variables)
- [Render outbound bandwidth](https://render.com/docs/outbound-bandwidth)
- [Supabase pricing](https://supabase.com/pricing)
- [Supabase PostgreSQL connection methods](https://supabase.com/docs/guides/database/connecting-to-postgres)
- [Supabase connection pooling and limits](https://supabase.com/docs/guides/database/connecting-to-postgres/pooling-and-limits)
- [Supabase compute, disk, and connection limits](https://supabase.com/docs/guides/platform/compute-and-disk)
- [Supabase Prisma guide](https://supabase.com/docs/guides/database/prisma)
- [Supabase backups](https://supabase.com/docs/guides/platform/backups)
- [Supabase database network restrictions](https://supabase.com/docs/guides/platform/network-restrictions)
- [Upstash Redis pricing](https://upstash.com/pricing/redis)
- [Upstash Redis billing and limits](https://upstash.com/docs/redis/overall/billing)
- [Upstash Redis eviction](https://upstash.com/docs/redis/features/eviction)
- [Upstash Redis TLS connection example](https://upstash.com/docs/redis/overall/getstarted)
- [Resend pricing](https://resend.com/pricing)
- [Hetzner Cloud Regular Performance plans](https://www.hetzner.com/cloud/regular-performance/)
- [Hetzner Cloud Cost-Optimized plans](https://www.hetzner.com/cloud/cost-optimized/)
- [LiveKit Cloud pricing](https://livekit.com/pricing)
- [LiveKit self-hosted deployment requirements](https://docs.livekit.io/transport/self-hosting/deployment/)
