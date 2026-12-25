# AMIR CHAT — Real-Data Transition Audit

**Mode:** Read-only audit  
**Prepared:** 2026-12-06  
**Application source inspected:** All 24 Dart files under `apps/mobile/lib/`  
**Backend scope inspected:** API controllers/services, Prisma schema, API clients, and Flutter widget-test expectations  
**Implementation status:** No feature or source implementation was performed

## 1. Executive Summary

The mobile app is an explicitly marked local preview, not a live-data client.
Its visible social content is primarily compile-time data in
`apps/mobile/lib/features/preview/data/local_demo_data.dart`, supplemented by
hardcoded values and local-only interaction state in individual screens.
There is no network-backed Flutter repository in use, no fake authentication
state, and no demo message/conversation dataset. `LocalHomeRepository` is a
placeholder that always returns `true`, but it is not consumed by the home
screen/controller.

The backend currently exposes only:

- `GET /api`
- `GET /api/health`
- `GET /api/liveness`
- `GET /api/readiness`

Feature controllers exist as empty NestJS scaffolds; there are no live user,
room, moment, gift, wallet, notification, or messaging endpoints. Prisma
contains only `User(id, handle, displayName, createdAt, updatedAt)`. The
Flutter `Dio` factory has no repository consumers; the package API client
implements health checks only.

The current UI and widget tests intentionally assert preview content and
interactions. Those expectations must be replaced as each feature switches
to server data. On API error, show a real error/retry state or a clearly
identified cache of previously fetched server data. Do not silently restore
packaged demo content.

## 2. Exact Demo-Data Inventory

The entries below are fictional local preview data, not evidence of real
accounts, activity, prices, balances, or room state. Example descriptions are
intentionally generic.

| ID | Exact source / symbol | Example of simulated content | Screens consuming it | Source kind | Proposed real replacement | Removal status |
|---|---|---|---|---|---|---|
| D01 | `apps/mobile/lib/features/preview/data/local_demo_data.dart` — `DemoUser`, `LocalDemoData.users` (five fixed records) | Fixed sample IDs/handles, localized display names, initials and avatar colors | Home, Discover, Moments, Profile, Room detail; via `DemoAvatar`/`UserMiniCard` | Hardcoded `static const` local records | User/profile endpoints: `GET /api/users/me`, `GET /api/users/:userId`, and paginated `GET /api/discovery/users`; persisted `User` plus profile/avatar metadata, follow/friend edges, and derived public stats | Remove from runtime lists as each screen becomes API-backed. Keep only isolated test fixtures, never as an API-error fallback. |
| D02 | Same file — `DemoRoom`, `LocalDemoData.rooms` (four records) | Fixed themed room titles/descriptions/categories, host IDs, colors and listener counts | Home, Discover, Rooms, Room detail; `RoomCard` | Hardcoded local records | `GET /api/rooms` with filters/pagination and `GET /api/rooms/:roomId`; PostgreSQL `Room` metadata and `RoomSession`, with live participant count/presence supplied by the approved real-time layer | Replace when list/detail contracts and loading/empty/error states ship. Keep gradients/icons as presentation only. |
| D03 | Same file — `DemoMoment`, `LocalDemoData.moments` (three records) | Fixed localized captions, author IDs, relative-time strings and illustrative icons | Home (first two), Moments feed | Hardcoded local records | `GET /api/moments`, `GET /api/users/:userId/moments`; PostgreSQL `Moment`, media metadata/reference, and author relation; actual timestamps formatted client-side | Remove runtime records with the feed integration; no fallback to sample captions or fixed times. |
| D04 | Same file — `DemoGift`, `LocalDemoData.gifts` (six entries) | Fixed localized gift names, category, icon/color and coin price | Gift Gallery and Room detail's gift-preview navigation; `GiftPreviewTile` | Hardcoded catalog/pricing data | `GET /api/gifts/catalog`; persisted `GiftCatalogItem` with server-owned active status, price/currency, localized labels and asset reference | The catalog fixture can be removed when the server catalog is available. The UI can remain read-only/clearly preview-only until then; never authorize a purchase from client price data. |
| D05 | `apps/mobile/lib/features/wallet/presentation/wallet_page.dart` — `WalletPage.build` | Hardcoded wallet and gift balances, recharge package amounts, and illustrative transaction rows/amounts | Wallet, reached from Profile | Hardcoded UI literals; no backend/mock response | `GET /api/wallet`, `GET /api/wallet/transactions`, `GET /api/wallet/products`; PostgreSQL account plus immutable ledger entries, server-defined products and transaction references | Remove the numeric values now when implementing the real screen; until ledger/API is approved, show a truthful unavailable/preview state without balance or transaction claims. |
| D06 | `apps/mobile/lib/features/profile/presentation/profile_page.dart` — `ProfilePage.build`, `_ProfileStat` | Fixed follower/following/friend counts, level and VIP badge | Profile | Hardcoded literals and unconditional presentation badge | `GET /api/users/me/profile` or public profile endpoint; `UserProfile`, relationship tables, and server-derived/authorized aggregate stats. Subscription/VIP state requires a separate authoritative entitlement contract. | Remove hardcoded claims as soon as the profile has server-backed fields; otherwise show a neutral placeholder or omit the field. |
| D07 | `apps/mobile/lib/features/rooms/presentation/room_detail_page.dart` — `_RoomDetailPageState.build` | Eight UI seats with a fixed subset occupied by demo users; room always looks live and displays a fixed listener count | Room detail | Locally constructed `List.generate`, `index < 4`, and D01/D02 records | `GET /api/rooms/:roomId` plus room participant/presence events; `Room`, `RoomSession`, participant/seat assignment state. Presence may be ephemeral, but server authorization and room state must be authoritative. | Remove all fixed occupancy/live values when real presence/join APIs exist. Until then retain the explicit no-audio preview notice and do not imply a live connection. |
| D08 | `apps/mobile/lib/features/discover/presentation/discover_page.dart` — `_following` and local `setState` handlers | Tapping Follow changes only an in-memory set | Discover | Locally generated interaction state; not persisted and lost on rebuild/process restart | Authenticated `POST /api/users/:userId/follow`, `DELETE /api/users/:userId/follow`, and relationship status in discovery response; `Follow`/relationship persistence | Remove local success behavior now or keep it explicitly disabled as preview. Do not render a successful follow state after a failed request. |
| D09 | `apps/mobile/lib/features/moments/presentation/moments_page.dart` — `_liked`, like count, comment/create handlers | Like state is keyed by list index; displayed count toggles between fixed values; comments/new-moment actions only show “unavailable” | Moments | Local-only state plus fixed count; dialogs/snackbars are UI stubs | `POST/DELETE /api/moments/:momentId/likes`, `GET/POST /api/moments/:momentId/comments`, `POST /api/moments`; `MomentLike`, `MomentComment`, and durable moment/media records | Remove simulated likes/counts immediately with integration; do not report a like/comment/post success unless server confirms it. |
| D10 | `apps/mobile/lib/features/moments/presentation/moments_page.dart` — story-like people strip and tap dialog | Every demo user appears as a story author; tapping opens generic sample text, not a persisted story | Moments | Locally derived list from D01 plus hardcoded dialog copy | If product confirms this is a story feature: `GET /api/stories` and `GET /api/stories/:id`; `Story`/media/expiry records. Otherwise remove the strip as a preview-only affordance. | Do not keep it as real story content. Product must confirm story semantics before adding a schema/API. |
| D11 | `apps/mobile/lib/features/home/presentation/home_page.dart` — notification button and `strings.noNotifications` | A fixed “all caught up” dialog appears regardless of server state | Home | Hardcoded empty-state dialog; no API call | `GET /api/notifications` with cursor/unread state; `Notification` records and read/seen state | Remove the unconditional empty-state claim now. Only show empty after a successful empty response; show error/retry on failure. |
| D12 | `apps/mobile/lib/features/home/data/home_repository.dart` — `LocalHomeRepository.checkFoundation`; `features/home/domain/home_state.dart` — `foundationReady`; `features/home/presentation/home_controller.dart` — `HomeController` | Repository always returns `true`; state defaults ready | No current screen consumer found; HomePage does not watch this controller/repository | Hardcoded placeholder return/state, not an API mock response | Remove unused placeholder or replace with an explicit feature repository/state only when a consumer and endpoint exist; health checks already have a separate contract | Can be removed when cleaning unused scaffolding; do not treat it as proof of API readiness or authentication. |
| D13 | `apps/mobile/lib/shared/widgets/amir_components.dart` — `DemoAvatar`, `DemoBadge`, `RoomCard`, `UserMiniCard`, `GiftPreviewTile`, `PreviewStatePanel` | Avatar initials/status dot, preview badge, room cards and gift tiles render D01–D04; preview loading/empty/error panel is a reusable visual component | Home, Discover, Rooms, Room detail, Moments, Profile, Gifts, Wallet, Settings | Widgets are hardcoded presentation; their supplied content comes from D01–D07 | Bind reusable cards to typed API models; avatar should use server image URL or a neutral initials fallback; presence indicator must come from real presence, not a constant green dot | Keep reusable layout and honest loading/empty/error widgets. Remove “Demo” semantics and local-data coupling as screens are integrated. |
| D14 | `apps/mobile/lib/core/localization/app_strings.dart` — preview/sample/no-payment/notification copy | Labels explicitly say preview/local data; room text states no audio connection; wallet text states no real payments | Home, Rooms, Room detail, Moments, Profile, Gifts, Wallet, Settings | Hardcoded localized UI copy, not a backend response | Keep truthful disclosures until each feature is real. Replace `noNotifications` with a state shown only after a successful empty API response; retain generic retry/unavailable text for actual failures | Preview disclaimers should remain until the corresponding feature is implemented. Do not remove safety/disclosure wording before the feature is real. |
| D15 | `apps/mobile/lib/core/theme/design_tokens.dart`, `core/theme/app_theme.dart`, `shared/constants/amir_chat_constants.dart`, plus icon/color use in widgets | Brand colors, spacing, gradients, generic icons and app name | App-wide | UI design assets/tokens, not simulated user content | No backend replacement. A server may provide an asset identifier/URL, while client design tokens render approved theme treatments. | Keep. Do not classify these design assets as demo data. |

### Other requested data categories

- **Messages/conversations:** no message, conversation, or chat-screen source
  was found in the 24 Dart files under `apps/mobile/lib/`. There is no fake
  conversation fallback to inventory. To add real messaging, propose
  `GET/POST /api/conversations`, `GET/POST
  /api/conversations/:conversationId/messages`, read receipts, and Socket.IO
  events backed by `Conversation`, `ConversationMember`, `Message`, and
  `MessageReadReceipt` persistence.
- **Rankings/leaderboards:** no ranking screen or ranking dataset was found.
  The profile level/counts in D06 are the only ranking-like numbers. If
  rankings become a product requirement, define a server-owned
  `GET /api/leaderboards` contract and a derived, freshness-stated aggregation;
  do not invent client scores.
- **Notifications:** no notification list/data model is present in Flutter;
  only the hardcoded no-notifications dialog in D11 exists.
- **Authentication:** no fake logged-in user, token, auth provider, or
  authenticated route state was found. The router simply starts at `/home`;
  authentication is absent, not simulated.
- **Mock API responses:** no mock HTTP response or API-backed fake repository
  was found. `LocalHomeRepository` is a local stub returning `true`, not a
  network mock and currently unused. `createApiClient()` constructs Dio but
  has no consumer in `apps/mobile/lib/`.
- **Avatars/assets:** no `Image.asset`, `Image.network`, `AssetImage`,
  `NetworkImage`, or `SvgPicture` usage was found under `apps/mobile/lib/`.
  `DemoAvatar` draws initials on colored circles. The per-user initials and
  colors are attached to D01 demo identities; the generic CircleAvatar/initial
  fallback is a UI treatment and may remain when driven by a real profile.

## 3. Flutter Screens Affected

| Screen / file | Data currently shown or simulated | Required real state |
|---|---|---|
| `apps/mobile/lib/features/home/presentation/home_page.dart` | D01 online strip, D02 featured rooms, D03 first moments, fixed notification-empty dialog | Home aggregation from successful API data; independent loading/error/empty states per section |
| `apps/mobile/lib/features/discover/presentation/discover_page.dart` | D01 users, D02 rooms, local filtering, local follow success | Server-paginated discovery/search and persisted follow state |
| `apps/mobile/lib/features/rooms/presentation/rooms_page.dart` | D02 room catalog and local search/category filtering | Server room list/filter with real empty/error states |
| `apps/mobile/lib/features/rooms/presentation/room_detail_page.dart` | D02 metadata, D01 host/members, fixed presence/listeners/seats, preview-only join | Server room detail, authorized participant/seat state, real-time presence, and a real audio join flow only after separately approved LiveKit integration |
| `apps/mobile/lib/features/moments/presentation/moments_page.dart` | D01 story strip, D03 feed, sample dialog, local likes/counts, disabled create/comments | Server feed/stories only if approved, durable likes/comments/posts and server timestamps |
| `apps/mobile/lib/features/profile/presentation/profile_page.dart` | First D01 user, D06 counts/level/VIP | Authenticated current profile and server-backed stats/entitlements |
| `apps/mobile/lib/features/gifts/presentation/gift_gallery_page.dart` | D04 catalog and prices; selection/detail is local and choice is disabled | Server catalog; any send action needs a server-authoritative transaction and idempotency |
| `apps/mobile/lib/features/wallet/presentation/wallet_page.dart` | D05 balance, products and transaction-like rows | Authoritative ledger/balance/product endpoints; no real payments are currently implemented |
| `apps/mobile/lib/features/settings/presentation/settings_page.dart` | Only a preview badge; language choice is real local presentation state | Keep language UI; remove preview badge only when the relevant app surface is no longer a preview |
| `apps/mobile/lib/shared/widgets/amir_components.dart` | Demo-bound rendering helpers, plus generic design and state widgets | Decouple content models from demo classes; keep layout, design tokens, and error/empty components |

The existing `apps/mobile/test/widget_test.dart` explicitly expects local room
search results, local moment reactions, demo wallet/gift previews, and a local
room-preview notice. Those tests are useful evidence of current behavior, but
must be rewritten as each area transitions; they are not evidence of live API
integration.

## 4. Existing API, Repository, and Database Coverage

### Existing backend endpoints

`apps/api/src/app.controller.ts` exposes only `GET /api`,
`GET /api/health`, `GET /api/liveness`, and `GET /api/readiness`.
`apps/api/src/auth/auth.controller.ts`,
`apps/api/src/users/users.controller.ts`,
`apps/api/src/rooms/rooms.controller.ts`,
`apps/api/src/moments` (no module/controller found),
`apps/api/src/gifts/gifts.controller.ts`,
`apps/api/src/wallet/wallet.controller.ts`,
`apps/api/src/notifications/notifications.controller.ts`, and
`apps/api/src/messaging/messaging.controller.ts` are empty controller
scaffolds or, for Moments, absent. The route-decorator inventory found no
feature endpoint in them.

`apps/api/prisma/schema.prisma` contains only `User` with `id`, unique
`handle`, `displayName`, `createdAt`, and `updatedAt`. There are no persisted
rooms, room sessions, moments, media assets, likes, comments, follows,
notifications, conversations, gifts, wallet accounts, or transactions.

### Existing clients/repositories

- `packages/api-client/src/index.ts` defines `ApiHealthClient` and
  `createApiHealthClient()` for health/liveness/readiness only.
- `apps/mobile/lib/core/data/dio_client.dart` constructs a Dio instance, but
  the factory has no consumer in `apps/mobile/lib/`.
- `apps/mobile/lib/features/home/data/home_repository.dart` declares only
  `checkFoundation()` and the local implementation always returns `true`;
  no screen/controller consumes it.
- Therefore there is currently no mobile repository method that can replace
  any D01–D14 runtime data.

### Proposed API and persistence by feature

| Feature | Proposed API surface | Required persistence/domain model |
|---|---|---|
| Profile/identity | `GET /api/users/me/profile`, `GET /api/users/:id`, `GET /api/users/:id/stats` | Existing `User` extended carefully; profile fields/avatar reference; relationships and derived aggregates |
| Discovery/follow | `GET /api/discovery/users`, `POST/DELETE /api/users/:id/follow` | `Follow`/relationship with unique actor-target pair and authorization |
| Rooms | `GET /api/rooms`, `GET /api/rooms/:id`, create/update only if product-admin use cases approved | `Room`, `RoomSession`, room host/metadata; real participant/seat state and event integration |
| Moments | `GET /api/moments`, `GET /api/users/:id/moments`, `POST /api/moments`, like/comment endpoints | `Moment`, media reference, `MomentLike`, `MomentComment`; server timestamps |
| Stories (conditional) | `GET /api/stories`, `GET /api/stories/:id` | `Story`/media/expiry only after product definition |
| Notifications | `GET /api/notifications`, read/seen mutation | `Notification`, recipient, created/read timestamps |
| Messaging (missing UI too) | Conversation list/create, message list/send, read receipts; Socket.IO events | `Conversation`, `ConversationMember`, `Message`, `MessageReadReceipt`, attachment metadata |
| Gift catalog/send | `GET /api/gifts/catalog`, `POST /api/rooms/:id/gifts` | `GiftCatalogItem`, gift-send record, idempotency and authoritative ledger transaction |
| Wallet/products | `GET /api/wallet`, `/transactions`, `/products` | Wallet account and immutable double-entry/ledger entries; recharge product/payment state only after payment-provider approval |
| Rankings/metrics | `GET /api/leaderboards` only if product scope approved | Derived aggregate/materialized data with explicit freshness and anti-manipulation rules |
| Home data | `GET /api/home` or compose independently versioned section endpoints | Aggregate from the above sources; section-level failures must not inject demo objects |

Endpoint names and schema names are proposals; contracts, privacy fields,
pagination, moderation, retention, authorization, real-time semantics, and
commercial behavior require review before implementation.

## 5. Static UI Assets Versus Simulated Content

**Keep as design/UI rather than replacing with API data:**

- `apps/mobile/lib/core/theme/design_tokens.dart` color, spacing, gradients,
  radii, motion and control sizes.
- `apps/mobile/lib/core/theme/app_theme.dart` Flutter theme configuration.
- `apps/mobile/lib/shared/constants/amir_chat_constants.dart` app branding.
- Generic iconography, layout, category chip presentation, localized labels,
  `PreviewStatePanel`, and initials as a neutral no-photo fallback.

**Treat as simulated product state, not harmless decoration:**

- Green online dots and the unconditional live indicator.
- The fixed room listener count and occupied seat assignments.
- D01-specific avatar colors/initials tied to fabricated users.
- Prices, balance, transaction-like rows, VIP entitlement, profile metrics,
  level, like counts, follows, and notification-empty claims.

`DemoBadge` and preview disclosures are honest UI signals today. Remove them
only as each associated feature becomes genuinely server-backed. Their
presence does not make the underlying simulated count, price, or user content
real.

## 6. Replacement Order and Dependencies

1. **API state contract and no-fallback policy.** Establish typed loading,
   successful-empty, successful-data, and error states. Use the existing
   `PreviewStatePanel` or an equivalent reusable presentation. No repo may
   return fixture data after network, parsing, authorization, or server error.
2. **Public room browse/detail (recommended first slice).** Add persistent
   room metadata and read-only list/detail endpoints; replace D02 and
   `RoomsPage`/`RoomDetailPage` read paths. Do not claim live presence or audio
   until those systems are actually integrated.
3. **Identity/profile and discovery.** Depends on approved identity/auth API
   from the Backend Phase 1B plan. Replace D01, D06 and D08; add paging,
   privacy filtering, and server-backed relationship state.
4. **Moments and social interactions.** Depends on identity and media
   ownership/moderation decisions. Replace D03, D09 and conditional D10.
5. **Notifications.** Add after event-producing features and identity; replace
   D11 and show empty only after a successful response.
6. **Messages/conversations.** New feature, not a demo-data replacement in the
   current UI. Add after identity/session authorization and Socket.IO
   authorization design.
7. **Gift catalog.** Replace D04 with a read-only server catalog before
   enabling any send operation.
8. **Wallet/transactions.** Replace D05 only after the authoritative ledger,
   idempotency, reconciliation, abuse controls, and any payment-provider
   contract are approved. Do not simulate a purchase or balance change.
9. **Live room state/audio.** After room authorization, define presence and
   seat ownership, then issue server-authorized LiveKit tokens. Never make a
   local seat selection look like a real join.
10. **Retire preview fixtures feature by feature.** Remove runtime imports,
    local fallback branches and old preview assertions; test fixtures may
    contain clearly named fake values only inside test scope.

## 7. Recommended First Real-Data Slice

Start with **read-only public room browse and detail**, not wallet, gifts,
messaging, voice join, or account creation:

1. Define `RoomSummary`/`RoomDetail` DTOs and `GET /api/rooms`,
   `GET /api/rooms/:roomId` contracts, including pagination, category and
   explicit non-live fields.
2. Add the minimum persistent `Room` metadata model and API repository.
   Do not add fake production seed records or live participant counters.
3. Add a Flutter `RoomsRepository` backed by Dio and an explicit state
   controller; make successful empty, loading, retryable error, and populated
   responses distinct.
4. Replace the `RoomsPage` list source first; then add room-detail data
   without fixed seats or a false live indicator.
5. Keep `RoomDetailPage` join action visibly unavailable until a real
   authorization/LiveKit flow exists.
6. Remove runtime `LocalDemoData.rooms` usage from the integrated paths and
   replace the current widget tests with API success/empty/failure assertions.

This is the smallest safely useful slice because it is read-only and avoids
inventing account, wallet, payment, or audio state. The API/schema changes
described here are future work and are not authorized by this audit.

## 8. Tests Proving No Fake Fallback After API Failure

For each repository-backed feature:

- **Loading:** delay the fake API response; assert a loading state and that no
  D01–D07 preview user/room/moment/gift names, balances, counts, or prices are
  rendered.
- **Server error/network timeout:** reject with transport/server error;
  assert an explicit error/retry state and verify no demo fixture appears.
- **Malformed response:** fail parsing/schema validation; assert error state,
  not a fabricated success object.
- **Successful empty response:** assert a truthful empty state; never fill it
  with local preview content.
- **Successful populated response:** assert only API response objects are
  rendered and server IDs/counters/prices are used.
- **Retry:** make first request fail and second succeed; assert the error
  clears only after the successful response and no fixture is shown in either
  state.
- **Unauthorized response:** assert protected data is cleared/hidden and
  authentication flow is entered; do not show a previous demo or another
  user's cached data.
- **Cache:** if real server cache is later approved, distinguish it from
  packaged fixtures, preserve user/tenant scope, and display stale status
  where required. Failure tests must assert that cache never contains demo
  seed values.
- **Interaction mutation:** follow/like/comment/send/join UI must remain
  pending until server confirmation; API failure restores authoritative
  server state and presents an error rather than showing success.
- **Static source guard:** add a test or review check that runtime feature
  repositories do not import `LocalDemoData` and that no feature error branch
  references demo fixtures.

Current Flutter widget tests in `apps/mobile/test/widget_test.dart` assert
demo room names, local likes and preview wallet/gift actions. Replace those
assertions incrementally with the cases above; never weaken them to merely
assert that a widget exists.

## 9. Acceptance Criteria by Replacement

| Replacement | Acceptance criteria |
|---|---|
| D01 profile/users | Only server-returned, authorized profile fields render; unauthenticated/private fields are not exposed; errors do not render sample identities; initials fallback is presentation-only |
| D02 room browse/detail | API pagination/filtering is honored; unknown room is a real not-found state; no fabricated live/listener/seat state; details do not imply audio join |
| D03 moments | Feed content and timestamps come from server; empty/error states are distinct; no sample captions/icons appear after failure |
| D04 gifts | Catalog IDs/names/prices are server-owned; stale client prices cannot authorize sending; failure does not show demo products as available |
| D05 wallet | Balance and ledger are backend-authoritative; no client-computed balance, fake transaction, purchase or payment; failure hides sensitive stale values according to policy |
| D06 profile metrics | Counts, level and entitlements are returned by authorized backend; no static VIP/follower value; privacy and freshness are documented |
| D07 rooms presence | Live/online/seat indicators come from authorized real-time source; clients cannot self-assign seats; absent presence is not treated as active |
| D08 follows | State persists server-side, is scoped to authenticated user, and returns to server truth after error/restart |
| D09 moment actions | Likes/comments/posts persist and are idempotent where needed; UI acknowledges only server success; retries do not duplicate actions |
| D10 stories | Implement only after product definition; expire and authorize through API; otherwise remove affordance and sample dialog |
| D11 notifications | “No notifications” appears only for successful empty response; unread/read state is persisted; request failure displays retry/error |
| D12 home placeholder | Remove unused constant-success repository/state or connect to a real typed repository; never equate constant readiness with data availability |
| Messaging (new) | No message appears until returned by API/socket; durable ordering, conversation authorization, unread/read state, reconnect and error behavior are tested |
| No-fake fallback policy | Automated widget/repository tests prove network, server, parse, empty, retry and unauthorized cases never render D01–D07 sample data |

## 10. Exact Inspected Scope

All 24 Dart files under `apps/mobile/lib/` were read:

- `apps/mobile/lib/main.dart`
- `apps/mobile/lib/core/config/app_config.dart`
- `apps/mobile/lib/core/data/dio_client.dart`
- `apps/mobile/lib/core/localization/app_strings.dart`
- `apps/mobile/lib/core/router/app_router.dart`
- `apps/mobile/lib/core/state/app_locale_controller.dart`
- `apps/mobile/lib/core/theme/app_theme.dart`
- `apps/mobile/lib/core/theme/design_tokens.dart`
- `apps/mobile/lib/features/discover/presentation/discover_page.dart`
- `apps/mobile/lib/features/gifts/presentation/gift_gallery_page.dart`
- `apps/mobile/lib/features/home/data/home_repository.dart`
- `apps/mobile/lib/features/home/domain/home_state.dart`
- `apps/mobile/lib/features/home/presentation/home_controller.dart`
- `apps/mobile/lib/features/home/presentation/home_page.dart`
- `apps/mobile/lib/features/moments/presentation/moments_page.dart`
- `apps/mobile/lib/features/preview/data/local_demo_data.dart`
- `apps/mobile/lib/features/profile/presentation/profile_page.dart`
- `apps/mobile/lib/features/rooms/presentation/room_detail_page.dart`
- `apps/mobile/lib/features/rooms/presentation/rooms_page.dart`
- `apps/mobile/lib/features/settings/presentation/settings_page.dart`
- `apps/mobile/lib/features/wallet/presentation/wallet_page.dart`
- `apps/mobile/lib/shared/constants/amir_chat_constants.dart`
- `apps/mobile/lib/shared/widgets/amir_components.dart`
- `apps/mobile/lib/shared/widgets/app_shell.dart`

Additional backend/integration evidence inspected:

- `apps/api/src/app.controller.ts` and feature controller route decorators
- `apps/api/prisma/schema.prisma`
- `packages/api-client/src/index.ts`
- `apps/mobile/test/widget_test.dart` for current demo expectations
- `docs/backend/BACKEND_PHASE_1B_IMPLEMENTATION_PLAN.md` as context only; this
  audit does not reproduce or revise the Phase 1B plan

## 11. Safety and Audit Conclusion

This is a read-only audit plus creation of this Markdown report. No application
source, tests, Prisma schema, migrations, infrastructure, manifests,
lockfiles, or environment files were edited. No SQL was executed. No database,
Redis, Docker, external service, or email provider was contacted. No
dependencies were installed. No feature was implemented.

The transition must be performed feature by feature. Demo fixtures may remain
as clearly scoped test fixtures, but must not be used by runtime error,
unauthorized, empty, or parsing-failure paths. UI design tokens and generic
layout assets are not demo user content and should be retained.
