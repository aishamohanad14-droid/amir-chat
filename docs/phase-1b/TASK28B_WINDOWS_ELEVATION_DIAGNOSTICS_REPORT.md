# B0 Task 28B — Windows Elevation Diagnostics Report

**Assessment date:** 2026-12-09  
**Mode:** Read-only diagnostics  
**Overall status:** **PASS WITH LIMITATIONS**  
**Settings changed / elevation attempted:** **NOT RUN**

## Executive summary

The current account is a direct member of the local Administrators group, but the current PowerShell process is running with a filtered, non-elevated token:

- The Administrators group appears in the process token as **Group used for deny only**.
- The process integrity level is **Medium**.
- `WindowsPrincipal.IsInRole(Administrator)` returns `False`.

Windows 10 Pro has UAC enabled, with administrator consent configured for the secure desktop. These findings are consistent with a normal non-elevated terminal session and do **not** show that elevation itself is unavailable. The normal supported resolution is to launch PowerShell/Windows Terminal or VS Code using **Run as administrator** and approve the UAC prompt.

The Run as administrator workflow was not invoked or tested, because this task authorizes read-only diagnosis only. Domain/Entra join indicators are absent, but MDM enrollment or local policy management cannot be ruled out from the checks performed.

## 1. Windows edition and version

**PASS — confirmed by read-only OS query.**

| Property | Result |
|---|---|
| Edition | Microsoft Windows 10 Pro |
| Version | `10.0.19045` |
| Build | `19045` |
| Architecture | 64-bit |

## 2. Local Administrators group membership

**PASS — direct membership confirmed.**

- `Get-LocalGroupMember` confirmed that the current account is directly present in the built-in local Administrators group.
- The account name and SID are intentionally omitted from this report.
- `whoami /groups` showed the Administrators SID as **Group used for deny only** in the current process token.

This distinction matters: group membership is confirmed, but the running process does not have an enabled Administrators token.

## 3. Current process integrity and elevation

**PASS — current token state confirmed.**

| Check | Result |
|---|---|
| `WindowsPrincipal.IsInRole(Administrator)` | `False` |
| Administrators group in token | Present, **deny-only** |
| Mandatory integrity level | **Medium** (`S-1-16-8192`) |
| Elevated process token | **No** |

The checks explain why administrative firewall-rule enumeration previously returned **Access is denied**. They do not indicate that the account lacks administrator-group membership.

## 4. UAC configuration

**PASS — values read from the Windows UAC policy registry path. No values were changed.**

| Value | Observed | Meaning |
|---|---:|---|
| `EnableLUA` | `1` | UAC is enabled |
| `ConsentPromptBehaviorAdmin` | `2` | Administrators are prompted for consent on the secure desktop |
| `PromptOnSecureDesktop` | `1` | UAC prompts use the secure desktop |
| `FilterAdministratorToken` | Not set/readable as a value | No conclusion drawn from this value |

The observed configuration supports the normal consent-based elevation workflow. This is a configuration finding, not proof that the prompt was displayed or accepted.

## 5. Organization management and policy status

**PASS WITH LIMITATIONS — no domain or Entra join was indicated; full management status is UNKNOWN.**

Read-only checks reported:

- `Win32_ComputerSystem.PartOfDomain`: `False`
- `dsregcmd /status`: `AzureAdJoined: NO`, `EnterpriseJoined: NO`, `DomainJoined: NO`, `WorkplaceJoined: NO`

These results indicate no current domain/Azure AD/Entra/enterprise/workplace join in the queried state. They do **not** establish that the PC is unmanaged. MDM enrollment, locally applied Group Policy, third-party endpoint management, or other organization controls were not conclusively assessed. No organization names, tenant IDs, device identifiers, or policy inventories were collected for this report.

## 6. Normal “Run as administrator” workflow

**NOT RUN — no elevation was attempted.**

Given the confirmed local Administrators membership and `EnableLUA=1`, the expected Windows-supported workflow is:

1. Open Start and find **PowerShell**, **Windows Terminal**, or **Visual Studio Code**.
2. Select **Run as administrator**.
3. Approve the consent prompt on the secure desktop.
4. In the new window, verify that `IsInRole(Administrator)` returns `True` before retrying any separately authorized administrative task.

This workflow was not launched or tested. If the option is unavailable, the prompt is denied, or policy prevents elevation, ask the PC owner or responsible administrator to resolve it through normal Windows account-management procedures. Do not lower UAC or attempt a bypass.

## 7. Actions not performed

**PASS — read-only boundary observed.** The OS version, group membership, current token integrity/elevation state, UAC registry values, and domain/device-join indicators were queried. No UAC or registry setting was changed; no account or group membership was changed; no elevation, credential prompt, or privilege-escalation attempt was made. No firewall rule, Docker resource, project source/configuration, service, or network setting was changed. No credentials or secrets were read.

Task28 firewall containment remains **BLOCKED** until an owner launches a normally elevated session and separately reruns its preflight. This report does not apply or authorize firewall changes.
