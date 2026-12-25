# B0 Task 22A — Read-Only Capacity and Image Assessment

**Task date:** 2026-12-08  
**Execution boundary:** Read-only diagnostics only. No builds, pulls, image changes, Docker lifecycle operations, database access, tests, cache cleanup, or configuration changes were performed.

## Executive assessment

**Overall finding: BLOCKED for a future runtime recovery pending host capacity remediation and image provenance review.**

- **Host physical memory: BLOCKED against the proposed threshold.** Three Windows available-memory counter readings ranged from 1,206.2 to 1,263.6 MiB (about 1.18–1.23 GiB); all nine recorded free-page readings ranged from 430,776 to 1,319,892 KiB (about 0.41–1.26 GiB). This is not a sustained-capacity measurement and is below the proposed 3 GiB minimum.
- **Host disk: BLOCKED against the proposed threshold.** The project and Windows system drive are both `C:`; free space ranged from 17.60 to 18.01 GiB during measurements, below the proposed 30 GiB minimum.
- **Docker Desktop memory: BLOCKED against the proposed threshold.** The daemon reports 4,039,753,728 bytes (about 3.76 GiB), below the proposed 4 GiB minimum.
- **Docker VM data filesystem: PASS against the proposed threshold.** A read-only filesystem query reported about 950.5 GiB available on `/mnt/docker-desktop-disk`. This is filesystem free space inside the VM, not host free space.
- **Existing B0 image: Present and identifiable locally; provenance NOT VERIFIED.** The image digest, creation time, OS/architecture, rootfs layers, and approval label were observed. No source/revision/base labels or evidence tying it to the current Dockerfile and lockfile were present.
- **Protected resources: PASS for read-only identity/status checks.** All named protected resources were found; protected containers were running and healthy and IDs matched the prior verification snapshot. None was targeted by a lifecycle command.

These are diagnostic findings only; they do not authorize a build or runtime operation.

## 1. Windows host capacity

The project resides on `C:`, which is also the Windows system drive. Measurements were taken over two brief three-sample windows. Physical memory changed materially between samples; these snapshots do not establish sustained availability.

### Timestamped host snapshots

Memory values are KiB as reported by `Win32_OperatingSystem`. Disk values are bytes as reported by `Win32_LogicalDisk`.

| Local timestamp (+03:00) | Physical total KiB | Physical free KiB | Available virtual KiB | Free pagefile KiB | Pagefile current use / allocated MiB |  C: free bytes |
| ------------------------ | -----------------: | ----------------: | --------------------: | ----------------: | -----------------------------------: | -------------: |
| 2026-12-08 14:38:20.290  |          8,260,716 |           543,312 |             5,066,100 |       Not sampled |                          Not sampled | 19,340,566,528 |
| 2026-12-08 14:38:30.353  |          8,260,716 |           686,096 |             5,315,780 |       Not sampled |                          Not sampled | 19,340,627,968 |
| 2026-12-08 14:38:35.925  |          8,260,716 |           751,648 |             5,219,276 |       Not sampled |                          Not sampled | 19,338,973,184 |
| 2026-12-08 14:41:34.017  |          8,260,716 |           430,776 |             4,119,476 |        13,931,368 |                       6,614 / 20,219 | 19,212,353,536 |
| 2026-12-08 14:41:49.165  |          8,260,716 |           532,612 |             4,420,880 |        14,094,796 |                       6,455 / 20,219 | 19,128,868,864 |
| 2026-12-08 14:42:02.509  |          8,260,716 |           586,144 |             4,448,560 |        14,084,280 |                       6,465 / 20,219 | 18,895,859,712 |

`Win32_PageFileUsage` reported `C:\pagefile.sys`, allocated base size 20,219 MiB, current use 6,455–6,614 MiB, and peak use 6,648 MiB in the three samples where collected. Available virtual memory and pagefile capacity do not substitute for free physical memory for a resource-intensive Docker build.

Windows' distinct available-physical-memory counter (`Win32_PerfFormattedData_PerfOS_Memory.AvailableBytes`) was sampled later:

| Local timestamp (+03:00) | Physical total KiB | Free physical KiB | Available physical bytes | Available physical MiB |         Committed / limit bytes |
| ------------------------ | -----------------: | ----------------: | -----------------------: | ---------------------: | ------------------------------: |
| 2026-12-08 14:54:40.217  |          8,260,716 |         1,319,892 |            1,293,316,096 |                1,233.4 | 23,774,191,616 / 29,408,284,672 |
| 2026-12-08 14:55:02.941  |          8,260,716 |         1,289,248 |            1,324,969,984 |                1,263.6 | 23,657,836,544 / 29,408,284,672 |
| 2026-12-08 14:55:13.468  |          8,260,716 |         1,228,868 |            1,264,754,688 |                1,206.2 | 23,712,280,576 / 29,408,284,672 |

These are additional spot checks, not a sustained observation. Reported `PagesPerSec` was 777, 4,615, and 2,869 in these samples respectively; it is not used as a pass criterion.

### Docker Desktop process memory

Captured at 2026-12-08 14:38:20.290, 14:38:30.353, and 14:38:35.925 (+03:00) using `Get-Process` working-set and private-memory counters. Figures below are observed ranges in MiB.

| Process                              | Observed working set | Observed private memory |
| ------------------------------------ | -------------------: | ----------------------: |
| `vmmem` (WSL VM)                     |          378.8–404.0 |         2,365.3–2,369.3 |
| `com.docker.backend` (two processes) |      26.6; 98.4–99.0 |       86.9; 152.9–153.8 |
| `com.docker.build`                   |              8.1–8.6 |                    54.7 |
| `Docker Desktop` processes           |            1.0–116.6 |               9.4–122.7 |

These are host process counters, not a direct measurement of guest allocations by process. In particular, `vmmem` private memory is not interchangeable with Docker daemon `MemTotal`.

### Host disk

`C:` capacity was 510,853,574,656 bytes. Free space ranged from 18,895,859,712 to 19,340,627,968 bytes (about 17.60–18.01 GiB), or roughly 3.7% of the drive. The project drive and Windows system drive are the same volume.

## 2. Docker Desktop capacity

### Docker context and engine

| Measurement                                     | Result                                                                                                | Exit code | Timestamp                   |
| ----------------------------------------------- | ----------------------------------------------------------------------------------------------------- | --------: | --------------------------- |
| Current context                                 | `desktop-linux`                                                                                       |         0 | 2026-12-08 14:41:34.294 +03 |
| Docker client/server and daemon OS/architecture | `29.6.2` / `29.6.2`; Linux `amd64`                                                                    |         0 | 2026-12-08 14:41:34.294 +03 |
| Docker daemon metadata                          | Docker Desktop, Linux `x86_64`, 4 CPUs, 4,039,753,728 bytes configured memory, root `/var/lib/docker` |         0 | 2026-12-08 14:41:36.651 +03 |
| Docker Compose                                  | `5.3.1`                                                                                               |         0 | 2026-12-08 14:38:25.630 +03 |
| Selected Buildx builder                         | `desktop-linux`, running, BuildKit `v0.31.2`, `linux/amd64` available                                 |         0 | 2026-12-08 14:38:31.831 +03 |

No context or Docker Desktop settings were changed.

### Docker usage

`docker system df -v` completed with exit 0 at 2026-12-08 14:38:34.194 (+03:00).

| Category    | Observed usage                               |
| ----------- | -------------------------------------------- |
| Images      | 5 total; 1.962 GB                            |
| Containers  | 18 total; 3 active; 155.6 kB writable layers |
| Volumes     | 3 total; 112.3 MB                            |
| Build cache | 2.202 GB                                     |
| B0 image    | 1.36 GB; no container currently uses it      |

The output is usage accounting, not free-space reporting for the VM filesystem.

### Docker VM filesystem and VHDX distinction

The read-only command `wsl.exe -d docker-desktop -u root -- df -B1 -P /mnt/docker-desktop-disk` exited 0 at 2026-12-08 14:44:12.645 (+03:00):

| Filesystem                                        |       Total bytes |    Used bytes |   Available bytes | Use |
| ------------------------------------------------- | ----------------: | ------------: | ----------------: | --: |
| `/dev/sdd`, mounted at `/mnt/docker-desktop-disk` | 1,081,101,176,832 | 5,294,956,544 | 1,020,813,864,960 |  1% |

This is the Docker Desktop VM data filesystem's reported capacity and free space (about 950.5 GiB available). It is distinct from Windows `C:` free space and does not guarantee that the dynamically backed host file can grow by that amount.

At 2026-12-08 14:44:13.759 (+03:00), `Get-Item` reported a `Length` of 6,120,538,112 bytes for `%LOCALAPPDATA%\Docker\wsl\disk\docker_data.vhdx` (about 5.70 GiB). This is the file length only; it is **not** claimed as the virtual maximum size or verified physically allocated host blocks. `Get-VHD -Path ...` could not run because the host authorization policy denied permission. Accordingly, the VHDX virtual-size/physical-allocation split is **NOT VERIFIED**. The Linux `df` measurement nevertheless provides a read-only figure for free space in the mounted Docker data filesystem.

## 3. Existing B0 image identity and provenance

`docker image inspect` with selected non-secret fields completed with exit 0 at 2026-12-08 14:47:09.757 (+03:00). The image was not run or modified.

| Field                                                        | Observed value                                                                                     |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------- |
| Tag                                                          | `amir-chat-b0-integration:ci`                                                                      |
| Image ID                                                     | `sha256:7600b5af467389e09aa539a6eb20347c7eac26ebf69f990e36b901f69434c9b5`                          |
| Repo digest                                                  | `amir-chat-b0-integration@sha256:7600b5af467389e09aa539a6eb20347c7eac26ebf69f990e36b901f69434c9b5` |
| Created                                                      | `2026-12-06T22:34:22.811145552Z` (`2026-12-07 01:34:22.811 +03:00`)                                |
| Repository tags                                              | `amir-chat-b0-integration:ci`                                                                      |
| OS / architecture                                            | `linux` / `amd64`                                                                                  |
| Root filesystem                                              | `layers`; 12 diff IDs                                                                              |
| `org.amir-chat.b0.integration`                               | `approved`                                                                                         |
| OCI source, revision, version, base-name, base-digest labels | Absent                                                                                             |

`docker history --no-trunc --format '{{.CreatedAt}}|{{.Size}}|{{.Comment}}' amir-chat-b0-integration:ci` exited 0 at 2026-12-08 14:41:36.698 (+03:00). It returned 20 history entries with timestamps, sizes, and BuildKit/debuerreotype comments. Recent entries were dated 2026-12-07 01:16–01:34 (+03:00), including entries of 800 MB, 9.18 MB, 7.45 MB, and 6.58 MB. The command intentionally omitted `CreatedBy` text and did not reveal build commands, source revisions, or build inputs.

Current source fingerprints, read locally at 2026-12-08 14:41:43.695 and 14:41:44.175 (+03:00):

| Current file                           | SHA-256                                                            |
| -------------------------------------- | ------------------------------------------------------------------ |
| `apps/api/Dockerfile.integration-test` | `A087E3859EA0219EAC33B1C7E28FFD8840F172581623585DC00B0309393CE1D6` |
| `pnpm-lock.yaml`                       | `E910F3D654C360741EFAA875099FE760ECD0EDE29F381C76D58195A2689D27BA` |

The image contains no inspected source/revision/base digest labels or attestation linking it to those current fingerprints. Its approval label is not provenance. The existing image **cannot be tied to the current Dockerfile or lockfile from the available metadata**; build reproducibility and base-image digest are **NOT VERIFIED**.

## 4. Proposed conservative thresholds

These are recommendations for a future preflight, not settings changed or an authorization to execute.

| Resource                                 | Proposed minimum before an approved build/runtime                                                                 | Rationale and uncertainty                                                                                                                                                                                       | Current result                                                                                      |
| ---------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| Host available physical memory           | At least 3 GiB in each of five samples spaced two minutes apart over 10 minutes, with no sustained downward trend | Leaves useful headroom for Windows and the IDE while Docker Desktop runs; avoids treating one transient sample as capacity. Actual build peak memory has not been measured.                                     | **BLOCKED** — Windows available-memory counter was 1.18–1.23 GiB; no sustained sample met threshold |
| Docker Desktop configured memory         | At least 4 GiB                                                                                                    | Provides a conservative baseline for package installation, Prisma generation, and PostgreSQL without implying that 4 GiB guarantees success. Raising this requires separate owner action and adequate host RAM. | **BLOCKED** — about 3.76 GiB                                                                        |
| Free host disk on the VHDX backing drive | At least 30 GiB                                                                                                   | Allows room beyond the current 1.36 GB image and 2.20 GB build cache for temporary image layers, downloads, logs, and VHDX growth. It does not authorize deleting Docker data.                                  | **BLOCKED** — about 17.60–18.01 GiB on `C:`                                                         |
| Free Docker VM data filesystem           | At least 20 GiB                                                                                                   | Allows temporary BuildKit/image growth while leaving a substantial reserve. This guest threshold must be paired with the host backing-drive threshold because the VHDX can only grow within host free space.    | **PASS** — about 950.5 GiB reported available; VHDX growth ceiling remains **NOT VERIFIED**         |

Recheck these over time immediately before any separately approved build. No threshold measurement proves the host will remain stable throughout a long build.

## 5. Commands and exit codes

All commands below were read-only. Successful Docker and WSL commands ran with exit code 0 unless noted.

### Windows host

- `Get-CimInstance Win32_OperatingSystem` — six timestamped samples; completed.
- `Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory` — three timestamped samples of `AvailableBytes`, commit, and page rates; completed.
- `Get-CimInstance Win32_PageFileUsage` — three samples; completed.
- `Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"` — six samples; completed.
- Three-sample PowerShell process query: `Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(Docker Desktop|com\.docker.*|vpnkit|dockerd|vmmem|wslhost)$' } | Select-Object ProcessName,Id,@{n='WorkingSetMiB';e={[math]::Round($_.WorkingSet64/1MB,1)}},@{n='PrivateMemoryMiB';e={[math]::Round($_.PrivateMemorySize64/1MB,1)}},@{n='CPUSeconds';e={if ($_.CPU -ne $null) {[math]::Round($_.CPU,1)} else {'NA'}}}` — completed.
- `Get-Item "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx"` — completed; file length recorded.
- `Get-VHD -Path "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx"` — **NOT VERIFIED**; denied by host authorization policy.

### Docker and WSL

- `docker context show` — exit 0.
- `docker version --format '{{.Client.Version}}|{{.Server.Version}}|{{.Server.Os}}|{{.Server.Arch}}'` — exit 0.
- `docker info --format 'Name={{.Name}}|OperatingSystem={{.OperatingSystem}}|OSType={{.OSType}}|Architecture={{.Architecture}}|CPUs={{.NCPU}}|MemoryBytes={{.MemTotal}}|DockerRoot={{.DockerRootDir}}'` — exit 0.
- `docker compose version --short` — exit 0.
- `docker buildx ls` — exit 0.
- `docker system df -v` — exit 0.
- `docker ps --all --no-trunc --format '{{.ID}}|{{.Names}}|{{.Status}}|{{.Label "com.docker.compose.project"}}|{{.Label "com.docker.compose.service"}}'` — exit 0.
- `docker network ls --no-trunc --format '{{.ID}}|{{.Name}}|{{.Driver}}|{{.Scope}}|{{.Labels}}'` — exit 0.
- `docker volume ls --format '{{.Name}}|{{.Driver}}|{{.Labels}}'` — exit 0.
- Exact-name `docker container inspect`, `docker network inspect`, and `docker volume inspect` commands for the eight protected resources — all exit 0; formats selected only identity, status/health, and Compose project/service labels.
- `docker image inspect --format '<selected identity, rootfs, and provenance-label fields>' amir-chat-b0-integration:ci` — exit 0. The actual format selected image ID, repo digests, creation, tags, OS/architecture, rootfs layer IDs, and specific approval/OCI labels; it did not inspect environment values.
- `docker history --no-trunc --format '{{.CreatedAt}}|{{.Size}}|{{.Comment}}' amir-chat-b0-integration:ci` — exit 0.
- `wsl.exe -d docker-desktop -u root -- df -B1 -P /mnt/docker-desktop-disk` — exit 0.

The container inventory command was `docker ps --all --no-trunc --format '{{.ID}}|{{.Names}}|{{.Status}}|{{.Label "com.docker.compose.project"}}|{{.Label "com.docker.compose.service"}}'` (exit 0, 2026-12-08 14:44:23.471 +03:00). The complete network inventory command was `docker network ls --no-trunc --format '{{.ID}}|{{.Name}}|{{.Driver}}|{{.Scope}}|{{.Labels}}'` (exit 0, 14:42:23.637 +03:00), and the complete volume inventory command was `docker volume ls --format '{{.Name}}|{{.Driver}}|{{.Labels}}'` (exit 0, 14:42:25.225 +03:00).

The exact selected-field image command was:

```powershell
docker image inspect --format '{{.Id}}|{{json .RepoDigests}}|{{.Created}}|{{json .RepoTags}}|{{.Os}}|{{.Architecture}}|{{.RootFS.Type}}|{{json .RootFS.Layers}}|{{index .Config.Labels "org.amir-chat.b0.integration"}}|{{index .Config.Labels "org.opencontainers.image.source"}}|{{index .Config.Labels "org.opencontainers.image.revision"}}|{{index .Config.Labels "org.opencontainers.image.version"}}|{{index .Config.Labels "org.opencontainers.image.base.name"}}|{{index .Config.Labels "org.opencontainers.image.base.digest"}}' amir-chat-b0-integration:ci
```

The protected-container format was `{{.Id}}|{{.Name}}|{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}|{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.service"}}`; it was applied separately to `amir-chat-postgres-1`, `amir-chat-redis-1`, and `amir-chat-phase2-test-postgres-1`. The protected-network format was `{{.Id}}|{{.Name}}|{{.Driver}}|{{index .Labels "com.docker.compose.project"}}`; it was applied separately to `amir-chat_default` and `amir-chat-phase2-test_internal`. The protected-volume format was `{{.Name}}|{{.Driver}}|{{index .Labels "com.docker.compose.project"}}`; it was applied separately to `amir-chat_postgres_data`, `amir-chat_redis_data`, and `amir-chat-phase2-test_pgdata`. All eight protected-resource inspect commands exited 0 between 2026-12-08 14:44:23.933 and 14:44:28.098 (+03:00).

During collection, several first-pass commands routed through `cmd.exe` mishandled Go-template braces/pipes and exited 255; subsequent PowerShell-native template calls also lost quotes around label keys and exited 64. One image template referenced unavailable `.Config.Image`/`.Parent` fields and exited 1. These were read-only errors; corrected direct-argument calls above succeeded. A WSL query for `/var/lib/docker` returned exit 1 because that path was not a mount point; the targeted `/mnt/docker-desktop-disk` query succeeded. No command with a failed quoting attempt changed Docker state.

## 6. Protected-resource preservation

Fresh read-only inspections completed at 2026-12-08 14:44:23–14:44:28 (+03:00). All three protected containers were running and healthy. Their full IDs matched the 2026-12-07 and earlier 2026-12-08 inventory records. Both protected networks and all three protected volumes were present with the expected Compose project labels. No container, network, volume, image, cache, or Docker setting was modified. The complete container/network/volume inventories were queried read-only.

## 7. Recommendation for the next authorized task

Do not begin runtime recovery on this snapshot. First, under separate owner direction, increase host headroom by ordinary user-controlled means (without Docker prune or deleting project resources), then repeat memory sampling for at least 10 minutes and confirm at least 30 GiB free on the `C:` backing drive. Confirm Docker Desktop has at least 4 GiB configured memory without changing it in this task. The VM filesystem has ample reported free space, but the VHDX virtual maximum/physical allocation remains unverified.

Before relying on the existing B0 image, establish its provenance. Prefer a separately authorized reproducible build from the approved Dockerfile and frozen lockfile, recording the resulting image ID/digest and build inputs/attestation. Any future build, image replacement, or PostgreSQL runtime recovery requires its own explicit authorization and must repeat the protected-resource baseline. Migrations and integration tests remain separate gates.

**Final status: BLOCKED for future runtime execution; Docker VM filesystem capacity is PASS, host capacity is below proposed thresholds, and existing image provenance is NOT VERIFIED.**
