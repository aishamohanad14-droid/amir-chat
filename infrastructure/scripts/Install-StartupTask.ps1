$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$startScript = Join-Path $PSScriptRoot 'Start-AmirChatServer.ps1'
if (-not (Test-Path $startScript)) {
  throw "Server startup script was not found: $startScript"
}

$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$powerShell = Join-Path $PSHOME 'powershell.exe'
$action = New-ScheduledTaskAction `
  -Execute $powerShell `
  -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -File `"$startScript`"" `
  -WorkingDirectory $repositoryRoot
$trigger = New-ScheduledTaskTrigger `
  -AtLogOn `
  -User $currentUser `
  -RandomDelay (New-TimeSpan -Seconds 45)
$principal = New-ScheduledTaskPrincipal `
  -UserId $currentUser `
  -LogonType Interactive `
  -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet `
  -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries `
  -StartWhenAvailable `
  -ExecutionTimeLimit ([TimeSpan]::Zero) `
  -RestartCount 3 `
  -RestartInterval (New-TimeSpan -Minutes 1) `
  -MultipleInstances IgnoreNew

Register-ScheduledTask `
  -TaskName 'AMIR Chat Server' `
  -Action $action `
  -Trigger $trigger `
  -Principal $principal `
  -Settings $settings `
  -Description 'Starts the local AMIR CHAT API and Docker services after user logon.' `
  -Force | Out-Null

Write-Output "Registered the AMIR Chat Server logon task for $currentUser."
Write-Output 'The task retries startup failures and logs to logs\server.log.'
