# API

The NestJS API uses the `/api` global prefix and serves Swagger UI at `/docs`.

## Selected implemented HTTP endpoints

| Method  | Path                                    | Behavior                                                                                                   |
| ------- | --------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| `GET`   | `/api`                                  | Returns the API greeting string.                                                                           |
| `GET`   | `/api/health`                           | Returns overall status (`ok` or `degraded`), a timestamp, and API, PostgreSQL, and Redis status fields.    |
| `POST`  | `/api/auth/register`                    | Creates a standard `USER` account and token pair; rate-limited per client IP.                              |
| `POST`  | `/api/auth/login`                       | Validates credentials and creates a token pair; rate-limited per client IP.                                |
| `POST`  | `/api/auth/google`                      | Verifies a Google ID token for the configured OAuth client and creates or reuses a server account.           |
| `POST`  | `/api/auth/refresh`                     | Rotates a refresh token and returns a new short-lived access token and refresh token; rate-limited per IP. |
| `GET`   | `/api/admin`                            | Example admin endpoint; requires a valid session and database role `ADMIN`.                                |
| `PATCH` | `/api/profiles/me`                      | Updates the authenticated user's display name and bio.                                                     |
| `POST`  | `/api/profiles/me/avatar`               | Validates, decodes, and re-encodes an image avatar for the authenticated user.                             |
| `GET`   | `/api/messaging/support/messages`       | Authenticated user's last 100 support conversation messages.                                               |
| `POST`  | `/api/messaging/support/messages`       | Persists a support conversation message and broadcasts it to connected clients.                            |
| `GET`   | `/api/messaging/rooms/:roomId/messages` | Last 100 messages for the given room ID.                                                                   |
| `POST`  | `/api/messaging/rooms/:roomId/messages` | Persists a room message and broadcasts it to connected clients.                                            |
| `GET`   | `/api/rooms`                            | Lists live rooms for the authenticated user.                                                               |
| `GET`   | `/api/rooms/:id/seats`                  | Returns the current room-seat roster.                                                                      |
| `POST`  | `/api/rooms/:id/seats/:seatIndex/join`  | Atomically claims a free seat or moves the user's existing seat to it; occupied destinations conflict.      |
| `DELETE`| `/api/rooms/:id/seats/leave`            | Releases the authenticated user's seat and revokes their active voice participant.                         |
| `PATCH` | `/api/rooms/:id/seats/mute`             | Changes the authenticated seated user's microphone permission.                                             |
| `POST`  | `/api/rooms/:id/voice-token`            | Issues a short-lived LiveKit listener or seat-scoped microphone token.                                      |
| `POST`  | `/api/rooms/:id/bans/:userId`            | Allows the room host to ban a participant and remove their seat.                                            |
| `DELETE`| `/api/rooms/:id/bans/:userId`            | Allows the room host to unban a participant.                                                               |
| `GET`   | `/api/wallet`                           | Authenticated user's coin balance and trial status.                                                        |
| `GET`   | `/api/wallet/transactions`              | Authenticated user's last 100 coin transactions.                                                           |
| `POST`  | `/api/wallet/verify-purchase`           | Verifies a Google Play product purchase before crediting its server-catalog coin amount.                   |
| `GET`   | `/api/subscriptions/vip/catalog`        | Server-defined VIP coin prices and 30-day duration.                                                        |
| `GET`   | `/api/subscriptions/vip`                | Authenticated user's wallet balance and active VIP subscription.                                           |
| `POST`  | `/api/subscriptions/vip`                | Atomically debits coins and purchases or renews a VIP tier.                                                |
| `GET`   | `/api/subscriptions/nobility/catalog`   | Server-defined nobility tiers, coin prices, and duration.                                                  |
| `GET`   | `/api/subscriptions/nobility`           | Authenticated user's wallet balance and active nobility subscription.                                     |
| `POST`  | `/api/subscriptions/nobility`           | Atomically debits coins and purchases or renews a nobility tier.                                           |
| `GET`   | `/api/friends`                          | Lists up to 100 accepted friends and their last known presence.                                            |
| `GET`   | `/api/friends/requests`                 | Lists pending incoming friend requests.                                                                   |
| `POST`  | `/api/friends/requests`                 | Sends a friend request by target user ID.                                                                 |
| `POST`  | `/api/friends/requests/:id/accept`      | Accepts an incoming friend request.                                                                        |
| `POST`  | `/api/friends/requests/:id/decline`     | Declines an incoming friend request.                                                                       |
| `DELETE`| `/api/friends/:userId`                  | Removes an accepted friend.                                                                               |
| `GET`   | `/api/users/search?q=...`               | Searches public profiles while excluding blocked users.                                                   |
| `GET`   | `/api/users/blocks`                     | Lists the authenticated user's blocked users and rooms.                                                     |
| `POST`  | `/api/users/blocks/users/:userId`       | Blocks a user and removes the friendship.                                                                 |
| `DELETE`| `/api/users/blocks/users/:userId`       | Unblocks a user.                                                                                           |
| `POST`  | `/api/users/blocks/rooms/:roomId`       | Blocks a room.                                                                                             |
| `DELETE`| `/api/users/blocks/rooms/:roomId`       | Unblocks a room.                                                                                           |
| `GET`   | `/api/notifications`                    | Lists the authenticated user's latest notifications and unread count.                                     |
| `POST`  | `/api/notifications/:id/read`           | Marks one owned notification as read.                                                                      |
| `PATCH` | `/api/notifications/read-all`           | Marks all owned notifications as read.                                                                     |
| `GET`   | `/api/messaging/direct`                 | Lists existing direct conversations with accepted friends.                                                 |
| `POST`  | `/api/messaging/direct/:peerId`         | Opens or creates a direct conversation with an accepted friend.                                            |
| `GET`   | `/api/messaging/direct/:peerId/messages`| Lists the latest messages in an allowed direct conversation.                                               |
| `POST`  | `/api/messaging/direct/:peerId/messages`| Persists and broadcasts a direct message; friendship and block rules are enforced.                        |
| `GET`   | `/api/gifts`                            | Lists the server-side gift catalog.                                                                        |
| `POST`  | `/api/gifts/send`                       | Atomically charges coins, records a gift, and broadcasts it to a seated room participant.                  |

Authenticated endpoints require `Authorization: Bearer <access-token>`.
Login, Google sign-in, and registration return `token` (backwards-compatible alias),
`accessToken`, `refreshToken`, and `user`. Access tokens expire after 15 minutes;
refresh tokens expire after 30 days and are stored only as SHA-256 hashes.
Refresh tokens rotate atomically on every use. Reuse of a previously rotated
token revokes all active sessions for that user and returns `401`.
The Flutter API client retries authenticated `401` responses once after a
single-flight refresh; token storage remains process-local and is not persisted
across app restarts.

Registration and login trim the handle and accept it with or without a leading
`@`; the API stores the canonical form with `@`. The remaining handle must be
2-30 ASCII letters, digits, underscores, periods, or hyphens. Registration
display names must be 2-60 characters, and passwords must be 8-256 characters;
no uppercase, number, or symbol rule is imposed. Validation responses include
safe per-field details in `validationErrors`; a handle already in use returns a
clear conflict response.

Google sign-in accepts only a Google-issued ID token. The API verifies its
signature, issuer, expiration, and audience against `GOOGLE_CLIENT_ID`; it
never trusts profile fields sent separately by the app. The Flutter build must
use the matching Web OAuth client ID as `GOOGLE_SERVER_CLIENT_ID` and, for iOS,
the platform OAuth client ID as `GOOGLE_IOS_CLIENT_ID`. The Google endpoint
returns an explicit service-unavailable response until the API client ID is
configured.

Messages are limited to 4,000 characters; room IDs accept 1-128 ASCII letters,
digits, periods, underscores, and hyphens. The schema migration must be applied
before messaging or purchase writes are available.

The Socket.IO namespace is `/chat` (WebSocket transport only). Supply the
session token as `auth.token` in the Socket.IO handshake. Authenticated clients
can emit `joinSupport`, `joinRoom` (`{ "roomId": "..." }`),
`joinDirectConversation` (`{ "userId": "..." }`), `sendSupportMessage`
(`{ "body": "..." }`), and `sendRoomMessage`
(`{ "roomId": "...", "body": "..." }`). Persisted messages are emitted as
`message` events. REST message sends are also broadcast to the corresponding
conversation. Successful room gifts emit `giftSent`; room game tools emit
`diceRolled` and `luckyNumberRolled`. Friend presence is broadcast as
`presenceUpdated` while connected. Support conversations are private per
account; room conversations are shared by room ID. There is no support-agent
console, room membership authorization, horizontal Socket.IO adapter, or
durable offline message queue in this implementation. Presence tracking is
process-local and should be backed by shared state before running multiple API
instances.

VIP and nobility subscriptions are charged in server-backed coins and last 30
days. They do not charge fiat currency; coin top-ups require verified Google
Play purchases through the wallet endpoint. Direct messages require an accepted
friendship, and either user's block prevents opening or sending to that
conversation. Room blocks and host blocks are checked server-side. Gifts can
only be sent to a seated user in a live room; the server verifies the catalog
price and debits the sender atomically.

The `/rooms` Socket.IO namespace also requires the session token in
`auth.token`. Authenticated namespace clients receive `roomsUpdated` after
room creation/updates or seat changes and should refetch `GET /api/rooms`.
Clients emit `joinRoom` with `{ "roomId": "..." }` to subscribe to authorized
seat updates; changes are broadcast as `seatsUpdated`. The `RoomSeat` and
`RoomBan` tables use forced PostgreSQL RLS. Unique constraints prevent
duplicate room seats, and seat reservation/ban operations serialize against
the room row. Moving seats is one database transaction; a conflicting target
leaves the existing seat unchanged. Seat rows represent server-side
reservations and mute state, not proof that a LiveKit media connection is
currently healthy. Voice-token grants expire after 60 seconds. A listener gets
`canPublish: false`; only a seated, unmuted user gets microphone publishing
permission. Muting, leaving, or a host ban removes the participant from LiveKit
and revokes its active token before the database transaction commits.

Local Compose starts LiveKit in development mode at `ws://localhost:7880`,
with TCP 7881 and UDP 7882 for media. The development `devkey` / `secret`
credentials are intentionally public and must never be used in production.
Production deployments need secret-managed API credentials, TLS, and reachable
WebRTC media ports. A host TCP port-forward does not route UDP media to a
physical Android device.

Registration and login are rate-limited to 10 attempts per client IP and
15-minute window using Redis. The API fails closed with `503` if Redis cannot
enforce that limit. Authentication/profile/room/gift DTOs use global
whitelisting and reject undeclared properties. API responses include CSP,
frame, MIME-sniffing, and referrer-policy headers; HSTS is sent in production.

Health checks query PostgreSQL and Redis rather than assuming they are healthy.
The API can start if Redis is unavailable and report a degraded health result.

## Google Play purchase verification

`POST /api/wallet/verify-purchase` accepts:

```json
{
  "purchaseToken": "<Google Play purchase token>",
  "productId": "coins_1000"
}
```

The coin amount comes only from the server-side `GOOGLE_PLAY_PRODUCTS` JSON
catalog; no client-supplied amount is trusted. The endpoint hashes the purchase
token and records it in the unique `PurchaseReceipt.tokenHash` key in the same
database transaction as the balance and transaction write. That key blocks
replay and concurrent duplicate crediting. Google Play Android Publisher verification and
acknowledgement are implemented in
[`google-play-receipt-verifier.ts`](../apps/api/src/wallet/google-play-receipt-verifier.ts).
Production use requires a Google service account authorized for the Android
Publisher API, the correct application package, and configured product IDs and
coin amounts. No Play credentials are included in this repository. Verification
has not been validated against a live Google Play account or purchase.

Required server configuration (see `.env.example`):

- `GOOGLE_PLAY_PACKAGE_NAME`: published Android application package.
- `GOOGLE_PLAY_PRODUCTS`: JSON object mapping product IDs to positive integer coin amounts.
- `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64`: base64-encoded service-account JSON. Keep the actual value in a secrets manager or untracked local environment file; never commit it.

`POST /api/wallet/coin-purchase` remains as a compatibility alias for
`verify-purchase`. Neither route credits coins when Google Play verification
is missing or fails.

The profile avatar endpoint accepts JPEG/PNG/WebP data up to 5 MB, verifies its
decoded image format and pixel limit, then re-encodes it without source
metadata. It has a route-specific 7 MB JSON parser; other JSON endpoints retain
a 100 KB request limit. General-purpose upload endpoints are not implemented.

The admin endpoint is protected by `AuthGuard` and a database-backed
`RolesGuard`; new accounts default to `USER`, and no account is automatically
granted `ADMIN`. Admin provisioning must be performed through a controlled
database operation. The web admin app is not itself an authorization boundary.

The database migrations separate public profile data into `PublicProfile` and
enable/force PostgreSQL RLS on 18 protected tables, including wallet,
subscription, friendship, block, direct-message, notification, presence, gift,
and room data. Authenticated HTTP and Socket.IO handlers run inside a
transaction with `app.current_user_id` set using parameterized `set_config`.
The production API refuses a superuser or `BYPASSRLS` database role and refuses
to start if required RLS is missing. `User` rows are self-scoped; profile rows
are intentionally readable to authenticated users.

## Swagger and contracts

NestJS creates its runtime Swagger document from controller metadata. The
Swagger setup includes bearer-auth metadata; the messaging and wallet
controllers use the session `AuthGuard`.

`docs/openapi.yaml` is the checked-in input for Dart client generation and may
not yet describe all runtime endpoints. It is separate from runtime Swagger;
consistency is reviewed manually until a contract-diff check exists. Generate
the Flutter client with:

```powershell
powershell -ExecutionPolicy Bypass -File infrastructure/scripts/generate-flutter-api.ps1
```

Generation requires Java and network access to download/use OpenAPI Generator.
The checked-in Dart app does not contain generated client code as a Phase 1
feature.

External or paid integrations are not assumed to be configured or available.
