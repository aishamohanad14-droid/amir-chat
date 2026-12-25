# AMIR CHAT — Phase 2.1-A Isolated PostgreSQL Setup Report

**Status:** Test PostgreSQL is running. This setup does not implement
authentication, modify the Prisma schema, or apply a database migration.

## 1. Execution summary

Created a standalone Compose project named `amir-chat-phase2-test` and started
only its PostgreSQL 16.6 service. It uses a dedicated project-owned named
volume and an internal-only Docker network. No host port is published. The
development Compose file and its PostgreSQL/Redis resources were not changed.

Docker Desktop is running with the local `desktop-linux` context
(`npipe:////./pipe/dockerDesktopLinuxEngine`), Docker Engine 29.6.2, and Docker
Compose v5.3.1. The existing development Compose file passed read-only
configuration validation before setup.

The configured image is
`postgres:16.6-alpine@sha256:589f3b24f30e60a2b33f79543ed51c8f897589bcde5c59f4dc0e814551eeeb0f`.
The resolved manifest and running image are `linux/amd64`; the PostgreSQL
binary reports version 16.6. The image was pulled from Docker Hub by digest.

## 2. Files and resources

Created in the project:

- `infrastructure/docker/compose.phase2-test.yaml`
- `docs/PHASE_2_1A_ISOLATED_POSTGRES_SETUP_REPORT.md`

Created outside the project:

- `%LOCALAPPDATA%\AMIR-CHAT\phase2-test\phase2-test.env`

The external file contains only `PHASE2_TEST_DB_NAME`,
`PHASE2_TEST_DB_USER`, and `PHASE2_TEST_DB_PASSWORD`. Its password was
generated using the operating system cryptographic random-number generator
(48 random bytes, represented as hexadecimal). The file and parent directory
have protected ACLs limited to the current user, SYSTEM, and local
Administrators. The values were not printed, included in this report, or found
in the PostgreSQL container logs. The Compose file contains variable
references, not credential values.

Resources created:

| Resource             | Name / configuration                                                 |
| -------------------- | -------------------------------------------------------------------- |
| Compose project      | `amir-chat-phase2-test`                                              |
| PostgreSQL container | `amir-chat-phase2-test-postgres-1`                                   |
| Database             | `amir_chat_phase2_test`                                              |
| Test database user   | `amir_phase2_test`                                                   |
| Image                | PostgreSQL 16.6 Alpine, pinned to the digest above                   |
| Volume               | `amir-chat-phase2-test_pgdata`, local, Compose-managed, not external |
| Network              | `amir-chat-phase2-test_internal`, bridge, `internal: true`           |
| Host port            | None                                                                 |
| Other services       | None; Redis was not added                                            |

## 3. Isolation verification

| Check                           | Result                    | Evidence                                                                                                                                                                                                                                                                                      |
| ------------------------------- | ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Local Docker context            | **PASS**                  | Active `desktop-linux` context resolves to Docker Desktop's local named pipe.                                                                                                                                                                                                                 |
| Proposed names were unused      | **PASS**                  | Exact container, volume, and network names were absent before startup.                                                                                                                                                                                                                        |
| Compose project identity        | **PASS**                  | Container, volume, and network Compose labels identify `amir-chat-phase2-test`.                                                                                                                                                                                                               |
| Compose service scope           | **PASS**                  | `docker compose config --services` returned only `postgres`.                                                                                                                                                                                                                                  |
| Image version and digest        | **PASS**                  | Running container references the pinned digest; image metadata is `linux/amd64`; binary reports PostgreSQL 16.6.                                                                                                                                                                              |
| Database/user configuration     | **PASS**                  | The external env file and Compose config guard matched the approved test DB and user; an in-container check verified those values and password presence without displaying them.                                                                                                              |
| PostgreSQL health               | **PASS**                  | Compose wait completed with the container `healthy`; its `pg_isready` probe uses the configured DB and user.                                                                                                                                                                                  |
| Network isolation               | **PASS**                  | The named network reports `internal=true`; its only attached container is the test PostgreSQL container. No service is attached to another network.                                                                                                                                           |
| No published ports              | **PASS**                  | Container port bindings are empty; `docker port` returned no mapping.                                                                                                                                                                                                                         |
| Volume isolation                | **PASS**                  | Dedicated local volume carries the test project labels and is mounted only by the test container. It is not external and does not match either development volume.                                                                                                                            |
| Secret file location and ACL    | **PASS**                  | File is outside the repository; ACL inheritance is disabled and only the current user, SYSTEM, and Administrators have access.                                                                                                                                                                |
| Secret leakage check            | **PASS**                  | Password was not printed and was absent from captured PostgreSQL logs. No project Compose configuration contains the generated value.                                                                                                                                                         |
| Development resources unchanged | **PASS**                  | Before/after snapshots showed the same `amir-chat` PostgreSQL/Redis container names and health states, development volumes, and development network. Existing development container project/config labels were unchanged. The development Compose file hash matched before and after startup. |
| Database contents / schema      | **NOT CHECKED BY DESIGN** | No database connection, SQL, Prisma, schema inspection, migration, seed, or fixture operation was performed.                                                                                                                                                                                  |
| External network reachability   | **NOT PROBED**            | No connectivity test was run. Docker-level isolation is evidenced by the internal-only network, no gateway, no other attachments, and no published port; this is not a claim about host or Docker Desktop implementation vulnerabilities.                                                     |
| Git diff                        | **NOT AVAILABLE**         | The workspace directory is not a Git repository. The files created by this task are listed above.                                                                                                                                                                                             |

The Compose configuration is isolated from the development Compose file and
does not extend/import it. All Compose invocations used the explicit test
project, the test-only env file, and the local Docker context. Application
environment override names (`DATABASE_URL`, `POSTGRES_*`, `PHASE2_TEST_*`,
`COMPOSE_*`, Docker host/context overrides, Redis URL, and Web API URL) were
checked and absent before startup.

## 4. Development environment integrity

Before startup, the existing development project was identified by its Compose
labels as `amir-chat`; it had PostgreSQL and Redis containers, the
`amir-chat_postgres_data` and `amir-chat_redis_data` volumes, and the
`amir-chat_default` network. The same names, project labels, and healthy
container states were present after test startup. The development Compose file
was not edited and its SHA-256 hash remained unchanged across startup.

No development or production database was contacted. Runtime database
contents and environment variables were deliberately not inspected. Therefore
the evidence establishes that this setup did not alter the observed
development Docker resources; it does not assert anything about database
contents.

The pre-existing development Compose file still contains its own fixed
development-only PostgreSQL credential. It was not used, copied, or changed.
It also publishes PostgreSQL and Redis on host ports without an explicit
loopback-only binding. That pre-existing exposure was left untouched under
this task's scope; review it separately if the development machine is used on
an untrusted network.

## 5. Safe operating commands

Run these commands from the repository root in PowerShell. They explicitly
target the isolated project and external test env file. Do not substitute the
development `.env` file.

Start or wait for the test PostgreSQL service:

```powershell
docker --context desktop-linux compose `
  --project-name amir-chat-phase2-test `
  --env-file "$env:LOCALAPPDATA\AMIR-CHAT\phase2-test\phase2-test.env" `
  -f infrastructure\docker\compose.phase2-test.yaml `
  up --quiet-pull -d --wait postgres
```

Stop only its PostgreSQL container without deleting the volume:

```powershell
docker --context desktop-linux compose `
  --project-name amir-chat-phase2-test `
  --env-file "$env:LOCALAPPDATA\AMIR-CHAT\phase2-test\phase2-test.env" `
  -f infrastructure\docker\compose.phase2-test.yaml `
  stop postgres
```

Start the already-created container after a stop:

```powershell
docker --context desktop-linux compose `
  --project-name amir-chat-phase2-test `
  --env-file "$env:LOCALAPPDATA\AMIR-CHAT\phase2-test\phase2-test.env" `
  -f infrastructure\docker\compose.phase2-test.yaml `
  start postgres
```

No teardown or volume deletion was performed. Do not use a broad Docker
cleanup command. Any future removal of this project's resources requires
separate approval and exact resource identity checks.

## 6. Commands and operations performed

- Read existing Docker Compose, Prisma, ignore, and relevant documentation
  files; no secret-bearing project environment file was opened.
- Checked Docker Engine/Compose versions, active context, and existing resource
  names, labels, and states.
- Validated existing development Compose configuration with
  `docker compose ... config --quiet`.
- Resolved the PostgreSQL manifest digest and verified the host platform.
- Created the standalone Compose file and the protected external test env
  file.
- Validated the isolated Compose configuration quietly with the explicit
  project, local context, and test env file.
- Started only the isolated PostgreSQL service and waited for health.
- Checked container/image metadata, version, health, port bindings, network,
  volume, project labels, secret-file ACL, and development resource snapshots.
- Checked PostgreSQL logs for the generated password without displaying log
  contents.

Two preliminary Compose validation attempts exited with code 125 because
Docker CLI options were initially placed before the Compose subcommand and
because a fully scrubbed child process could not discover the Compose CLI
plugin. Neither attempt created or changed Docker resources. The corrected
direct Compose invocation with `-p` under the explicit local context passed
before startup.

## 7. Explicit scope confirmation and limitations

- No Prisma command was run.
- No SQL was executed and no database was queried.
- No schema, migration, seed, or fixture was created or applied.
- No development or production database was contacted.
- No dependency or package file was changed.
- The existing development Compose file, containers, volumes, and network
  were not changed or stopped.
- The test PostgreSQL service is left running as requested.
- No claim is made that the database is “fully isolated” from every host-level
  threat; the checks above establish the configured Docker-level isolation
  only.
