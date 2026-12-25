# AMIR CHAT — Operational Run Report

**Date:** 2026-12-22  
**Scope:** Environment health, database migrations/RLS, Admin bootstrap safety, and Android APK installation.

## 1. Executive summary

- PostgreSQL and Redis development containers are healthy.
- LiveKit, Web, Admin, Swagger, and the API are currently reachable.
- Prisma reports 12 migrations found and all migrations applied.
- `amir_runtime` is now `NOSUPERUSER`, `NOBYPASSRLS`, and `LOGIN`.
- Forced RLS is enabled on `User`, `Room`, and `RoomSeat`.
- Ban, room-close, and seat-eviction operations passed in a transaction that was rolled back; no test rows remain.
- The Admin bootstrap script is configured to require `MIGRATION_DATABASE_URL` and was safely tested with a valid nonexistent handle.
- No Admin account was created; the database currently has no Admin account.
- A debug APK was built, installed on the authorized Android device, and launched.
- ADB TCP reverse forwarding is active for API port 3001 and LiveKit port 7880.

## 2. Service health

| Service | Status | Evidence |
|---|---|---|
| PostgreSQL development | `healthy` | `amir-chat-postgres-1` is running and healthy |
| Redis development | `healthy` | `amir-chat-redis-1` is running and healthy |
| Redis command probe | PASS | `redis-cli ping` returned `PONG` |
| API | HTTP 200 | `http://127.0.0.1:3001/api` |
| API health | HTTP 200, `ok` | PostgreSQL and Redis both `ok` |
| Swagger | HTTP 200 | `http://127.0.0.1:3001/docs` |
| Web | HTTP 200 | `http://127.0.0.1:3000` |
| Admin | HTTP 200 | `http://127.0.0.1:3002` |
| LiveKit | TCP PASS | Ports 7880 and 7881 accept connections |
| LiveKit HTTP probe through ADB | HTTP 200 | Port 7880 responded through the phone reverse |

LiveKit port 7882 is published as UDP by Docker. ADB reverse forwarding used for this run is TCP-only.

## 3. Migration and database status

The following command reported 12 migrations found and the database schema up to date:

```powershell
pnpm --filter api exec prisma migrate status
```

The final two database migrations created for this operational run are:

- `20261222060000_runtime_security_hardening`
- `20261222070000_room_admin_visibility`

The new security migration:

- sets `amir_runtime` to `NOSUPERUSER`, `NOCREATEDB`, `NOCREATEROLE`, `NOINHERIT`, and `NOBYPASSRLS`;
- enables and forces RLS on `Room`;
- grants `UPDATE` on `User.isBanned` and `User.updatedAt`;
- grants `UPDATE` on `Room.isLive` and `Room.updatedAt`;
- adds an Admin-only Room update policy.

The follow-up migration adds an Admin-only Room SELECT policy so Admin operations can see and close an existing room.

No SQL, migration credential, password, or secret value is reproduced in this report.

## 4. RLS and runtime-role verification

Final PostgreSQL role state:

| Check | Result |
|---|---|
| `amir_runtime` | exists |
| `rolbypassrls` | false |
| `rolsuper` | false |
| Login | enabled |

In PostgreSQL, `rolbypassrls=false` means the role cannot bypass RLS.

Final RLS state:

| Table | RLS enabled | RLS forced |
|---|---|---|
| `User` | yes | yes |
| `Room` | yes | yes |
| `RoomSeat` | yes | yes |

The rollback-only moderation test created temporary data inside one transaction, changed role context to `amir_runtime`, set the Admin RLS context, and tested:

| Operation | Result |
|---|---|
| Ban a user | `UPDATE 1`, `isBanned=true` |
| Close a room | `UPDATE 1`, `isLive=false` |
| Evict a room seat | `DELETE 1`, zero seats remained |
| Data cleanup | `ROLLBACK`; temporary User/Room/RoomSeat counts returned to zero |

No test data remains.

## 5. Admin bootstrap safety

The bootstrap script already uses `MIGRATION_DATABASE_URL` and rejects missing or malformed handles, test mode, missing confirmation, unknown accounts, and databases that already contain an Admin.

Test command shape used:

```powershell
Set-Location apps/api
$env:INITIAL_ADMIN_HANDLE = "@missing_admin_2026"
$env:ADMIN_BOOTSTRAP_CONFIRM = "YES_CREATE_FIRST_ADMIN"
node --env-file=.env scripts/bootstrap-admin.mjs
Remove-Item Env:INITIAL_ADMIN_HANDLE,Env:ADMIN_BOOTSTRAP_CONFIRM
```

Result:

- Exit code: 1
- Reason: no existing account matched the nonexistent handle
- Database changes: none
- Existing Admin count: zero
- No Admin was created automatically

Manual PowerShell bootstrap command for a real, already-created account:

```powershell
Set-Location C:\Users\HP\Desktop\amir\amir-chat\apps\api
$env:INITIAL_ADMIN_HANDLE = "@your-existing-user-handle"
$env:ADMIN_BOOTSTRAP_CONFIRM = "YES_CREATE_FIRST_ADMIN"
node --env-file=.env scripts/bootstrap-admin.mjs
Remove-Item Env:INITIAL_ADMIN_HANDLE,Env:ADMIN_BOOTSTRAP_CONFIRM
```

Use the exact handle of an existing account. The script will refuse promotion if an Admin already exists or the account is missing.

## 6. Android device and APK

ADB device:

| Device field | Value |
|---|---|
| Serial | `A6TYNU2917403380` |
| State | authorized/`device` |
| Model | VNE-LX2 |

ADB reverse forwarding:

```powershell
adb -s A6TYNU2917403380 reverse tcp:3001 tcp:3001
adb -s A6TYNU2917403380 reverse tcp:7880 tcp:7880
```

Forwarding is active for TCP ports 3001 and 7880.

APK build command:

```powershell
Set-Location C:\Users\HP\Desktop\amir\amir-chat\apps\mobile
flutter build apk --debug --dart-define=API_BASE_URL=http://localhost:3001
```

Build result:

- Exit code: 0
- Output: `build\app\outputs\flutter-apk\app-debug.apk`
- Size: 205,640,943 bytes
- Package: `com.amirchat.mobile`
- Version name: `1.0.0`
- Version code: `1`
- Minimum SDK: `24`
- Target SDK: `36`

Installation:

- `adb install -r` completed with `Success`
- The app was launched with `com.amirchat.mobile/.MainActivity`
- The foreground activity package is `com.amirchat.mobile`

Phone API check through ADB reverse:

```text
{"status":"ok","dependencies":{"api":"ok","postgres":"ok","redis":"ok"}}
```

Phone LiveKit TCP check through ADB reverse:

- Port 7880 responded with HTTP 200

ADB reverse forwarding does not provide a standard UDP relay for LiveKit RTC port 7882. UDP voice transport may require LAN reachability, VPN/Tailscale or a network route with UDP forwarding, or a properly deployed LiveKit server.

## 7. PowerShell verification commands

```powershell
docker ps
adb -s A6TYNU2917403380 devices -l
adb -s A6TYNU2917403380 reverse --list
adb -s A6TYNU2917403380 shell dumpsys package com.amirchat.mobile
Invoke-RestMethod http://127.0.0.1:3001/api/health
Invoke-WebRequest http://127.0.0.1:3000
Invoke-WebRequest http://127.0.0.1:3002
Invoke-WebRequest http://127.0.0.1:3001/docs
```

## 8. Local service links

- Web: http://localhost:3000
- API: http://localhost:3001
- API health: http://localhost:3001/api/health
- Swagger: http://localhost:3001/docs
- Admin: http://localhost:3002
- LiveKit signaling port: http://localhost:7880
- LiveKit RTC TCP: localhost:7881
- LiveKit RTC UDP: localhost:7882

## 9. Remaining limitations

- No real Admin account was created.
- LiveKit UDP port 7882 is not routed by ADB reverse.
- No external network or public LiveKit domain was configured.
- The APK is debug-signed and is appropriate for local testing only.
- The build emitted informational package/Kotlin warnings and succeeded.
- Existing Next.js Web/Admin processes were reused rather than replaced.
