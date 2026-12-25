# Database

PostgreSQL is the configured relational database. Prisma schema and migration
files are under `apps/api/prisma`; the Prisma 7 configuration is
`apps/api/prisma.config.ts`.

## Local setup

The Docker Compose file provides PostgreSQL on port 5432 and Redis on port 6379. The Compose PostgreSQL password is a known development-only value; do not
reuse it outside local development.

From the repository root in PowerShell, copy the example to the API's private
environment file if it does not exist:

```powershell
if (-not (Test-Path apps/api/.env)) {
  Copy-Item .env.example apps/api/.env
}
$databaseUrlLine = Get-Content apps/api/.env |
  Where-Object { $_ -match '^DATABASE_URL=' } |
  Select-Object -First 1
if (-not $databaseUrlLine) {
  throw 'DATABASE_URL is missing in apps/api/.env'
}
$env:DATABASE_URL = $databaseUrlLine.Substring('DATABASE_URL='.Length).Trim().Trim('"').Trim("'")
pnpm --filter api prisma:generate
pnpm --filter api exec prisma migrate status
```

Prisma's config reads `DATABASE_URL` from the process environment. Loading
`apps/api/.env` into the PowerShell process is needed for Prisma CLI commands;
the API itself loads that file through Nest ConfigModule when started from its
package directory. Repeat the environment setup in each new terminal before
Prisma CLI commands.

The API's `DATABASE_URL` must use the non-owner `amir_runtime` role with
`NOBYPASSRLS`. This role has column-level update permission for `User.isBanned`
and `User.updatedAt` so the admin moderation path can change account status
without granting the API permission to update protected account fields such as
`role` or `coinBalance`.
Database migrations need a separate owner credential in
`MIGRATION_DATABASE_URL`; Prisma CLI uses it for schema migrations while the
running API ignores it. Keep both values in the untracked local environment
file or a secrets manager; never use the migration credential for the API.

To apply pending development migrations, run `pnpm --filter api prisma:migrate`.
This is a database-changing command; Prisma may prompt for a migration name.

## Row-level security and session context

The migrations add database-backed `User.role`, refresh-token rotation
records, separate public profile fields into `PublicProfile`, and enable
forced PostgreSQL RLS on protected tables including `Room`, `RoomSeat`, and
`RoomBan`. The social/economy migration adds `VipSubscription`,
`NobilitySubscription`, `FriendRequest`, `Friendship`, `UserBlock`,
`DirectConversation`, `DirectMessage`, `AppNotification`, and `UserPresence`,
and adds a room reference to `GiftTransaction`. All 18 protected tables have
forced RLS. `User` rows are deny-by-default unless the transaction-local
`app.current_user_id` matches or a limited authentication action is active.
Public profile reads are available to authenticated users. Authenticated users
can list and read live rooms; room inserts are restricted to the authenticated
host ID, and room moderation remains limited to the admin RLS context.
The API sets identity with parameterized `set_config` inside the same Prisma
transaction as each authenticated HTTP or Socket.IO handler; never set it at
pooled-connection scope or accept it from request data.

Login, registration, and refresh execute in a distinct transaction-local
`app.auth_action` context. After account lookup or registration, the service
sets the authenticated user ID for subsequent writes. The public room-chat
policy currently permits any authenticated user to access `ROOM` conversations,
matching existing application behavior; introduce room membership records and
policies before making room access private.

`RoomSeat` has a unique `(roomId, seatIndex)` primary key and a unique
`(roomId, userId)` constraint so a user cannot claim multiple seats in one
room. Join and ban transactions lock the room row before checking seat/ban
state. RLS permits users to manage their own seats, permits the room host to
remove seats, and permits only the room host to create or remove room bans.

In production, startup verifies the connected PostgreSQL role is neither a
superuser nor `BYPASSRLS` and verifies that forced RLS is enabled on all 18
protected tables, including the newly added social/economy data. Run migrations
using a separate migration/owner credential; the application credential must
have only the runtime privileges it needs.

The API's health handler runs a read-only `SELECT 1`. Redis health is checked
separately with `PING`.
