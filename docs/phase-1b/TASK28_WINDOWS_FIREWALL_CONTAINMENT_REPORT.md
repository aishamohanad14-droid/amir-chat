# B0 Task 28 — Windows Firewall Containment Report

**Assessment date:** 2026-12-09  
**Status:** **BLOCKED** — no firewall rules were created  
**Remote reachability:** **NOT VERIFIED**

## Executive result

Task28 could not safely proceed because the current PowerShell process is **not running as Administrator**. An attempt to enumerate active inbound firewall rules returned **Access is denied**. The named-rule lookup returned no result, but its errors were suppressed and therefore does **not** prove that either named rule is absent.

No privilege escalation was attempted. No firewall changes were made. In particular, the inability to verify existing rules means duplicate/conflicting rule state could not be ruled out. Stop here and rerun the task from a separately owner-opened elevated PowerShell/VS Code session.

## Initial network state

| Property | Observed value |
|---|---|
| Current interface | Wi-Fi, localized alias displayed as `شبكة Wi-Fi` (the returned value contains bidirectional text marks; preserve the exact live value rather than retyping it) |
| Interface index | `28` |
| IPv4 address | `192.168.1.3` |
| Prefix | `/24` |
| Derived subnet | `192.168.1.0/24` |
| Network category | **Public** |
| Network profile name | Omitted; it may reveal the Wi-Fi network name |

No interface or network profile was changed.

## Initial firewall state and access limitation

`Get-NetFirewallProfile -PolicyStore ActiveStore` succeeded and reported:

| Profile | Enabled | Default inbound | Default outbound |
|---|---:|---|---|
| Domain | True | Block | Allow |
| Private | True | Block | Allow |
| Public | True | Block | Allow |

The current Wi-Fi profile is Public. No firewall profile setting or default policy was changed.

The installed `New-NetFirewallRule` command syntax supports these relevant parameters:

- `-Direction`, `-Action`, `-Protocol`
- `-LocalPort`, `-RemoteAddress`
- `-InterfaceAlias`
- `-Profile`

The reported parameter types include `InterfaceAlias: WildcardPattern[]`, `RemoteAddress: String[]`, `LocalPort: String[]`, and `Profile` as the NetSecurity profile enum. This confirms the installed cmdlet exposes the requested scoping parameters; it does not by itself prove a created rule would be effective through Docker Desktop’s published-port packet path.

Firewall-rule inspection result:

- Exact-name lookups were attempted for `AMIR-CHAT-BLOCK-REMOTE-POSTGRES-5432` and `AMIR-CHAT-BLOCK-REMOTE-REDIS-6379`.
- The lookups produced no displayed rows, but errors were suppressed for that query.
- A subsequent ActiveStore inbound-rule enumeration failed with **Access is denied**.
- Therefore, existence/configuration of the named rules and relevant preexisting rules are **NOT VERIFIED**. No duplicate or conflicting-rule conclusion can be made from the empty lookup output.

The current process reports `ADMINISTRATOR=False`. No `New-NetFirewallRule` command was run.

## Intended rule design (not applied)

The separately named rules remain the requested design only:

| Intended rule name | Direction | Action | Protocol | Local port | Remote address | Interface | Profile |
|---|---|---|---|---:|---|---|---|
| `AMIR-CHAT-BLOCK-REMOTE-POSTGRES-5432` | Inbound | Block | TCP | 5432 | LocalSubnet | Current Wi-Fi interface only, using the exact current alias if supported reliably | Public |
| `AMIR-CHAT-BLOCK-REMOTE-REDIS-6379` | Inbound | Block | TCP | 6379 | LocalSubnet | Current Wi-Fi interface only, using the exact current alias if supported reliably | Public |

Only Public is proposed because that is the active profile. No outbound restriction, broad inbound allow, other port, or loopback-blocking rule is part of this design.

**Rules created:** None.  
**Rules already present:** **NOT VERIFIED.**  
**Rule settings verified:** None; no new rule exists to inspect.

## Verification results

| Required verification | Result |
|---|---|
| Both named rules exist and match the requested settings | **BLOCKED** — creation did not occur; existing rule inventory inaccessible |
| Windows Firewall remains enabled | **PASS** — Domain, Private, and Public were enabled in the initial snapshot; no changes were made |
| Default inbound/outbound policies unchanged | **PASS** — initial policies were recorded; no policy-changing command was run |
| No unrelated rules modified | **PASS** — no firewall rule was modified or created |
| Loopback access left untouched | **PASS WITH LIMITATIONS** — no rule or other setting was changed; functional PostgreSQL/Redis loopback access was not tested |
| Docker IDs, networks, and volumes unchanged | **PASS** — only read-only Docker inventory commands were used; identities recorded below |
| Remote TCP reachability | **NOT VERIFIED** — no test from another device was performed |

Firewall configuration checks are not proof of actual network isolation. Docker Desktop may route published ports differently from ordinary Windows inbound traffic. No claim is made that LAN access to either service is blocked.

## Protected Docker resource inventory

Read-only Docker inspection before any change recorded:

| Service | Container ID | Network | Volume |
|---|---|---|---|
| AMIR CHAT PostgreSQL | `28b7905bd3c06c8be06f0f36f25ba0ab7bb13767c2c4a6b5dc45b9e08f5e04ba` | `amir-chat_default` (`Internal=false`) | `amir-chat_postgres_data:/var/lib/postgresql/data` |
| AMIR CHAT Redis | `e9d5ffe65e0d91d8167806777ba0ee7a75db630056911914036eca96bb6eee07` | `amir-chat_default` (`Internal=false`) | `amir-chat_redis_data:/data` |
| Phase 2 test PostgreSQL | `c5a3cc31d02f492f6959b94b5a815527d32bffc91ce4dafdda686c89a2c2ff92` | `amir-chat-phase2-test_internal` (`Internal=true`) | `amir-chat-phase2-test_pgdata:/var/lib/postgresql/data` |

Network IDs:

- `amir-chat_default`: `babd6fd7f811cc464d9c3eb9b3eeb2c5558e71b5d34b3c21019bff5bbd172434`
- `amir-chat-phase2-test_internal`: `46c53ccff64c60b6930a284188ab96ba4f0a1c09dd72d29ec7fa9c4471a6f3bb`

No Docker lifecycle, Compose, configuration, or data operation occurred. The container IDs, networks, and volume attachments were not changed by this task.

## Rollback information

No rules were created, so there is nothing from this task to roll back. If a future elevated execution succeeds, record the created rule names and exact filters, and remove only those two rules if rollback is later authorized. Do not remove any preexisting or unrelated rule.

## Required owner action and limitations

1. Owner must reopen PowerShell or VS Code **as Administrator** through the normal Windows UI; no elevation was attempted here.
2. Rerun the preflight in that elevated session, including exact-name checks and a complete relevant-rule inventory. Confirm both names are unused and identify any matching preexisting rules before creating anything.
3. If an intended rule already exists, do not create a duplicate. If a name exists with different settings, stop for owner review rather than modifying it.
4. Only after the elevated preflight is clear, apply the two narrowly scoped rules and verify every filter.
5. Any future reachability test requires separate safe authorization and must not authenticate to PostgreSQL/Redis or send application protocol commands.

No API, Android, Docker, database/cache, build, deployment, router, or network-profile action is authorized by this report. B0 remains **BLOCKED**.

## Confirmation

**No firewall rule was created or modified.** Windows Firewall was not disabled and its default policies were not changed. No Docker container, network, volume, project source, or configuration was modified. The only project file created for this task is this requested report.
