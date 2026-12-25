$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$logsDirectory = Join-Path $repositoryRoot 'logs'
$logFile = Join-Path $logsDirectory 'server.log'
$null = New-Item -Path $logsDirectory -ItemType Directory -Force
$apiPort = 3001
$apiEnvironment = Join-Path $repositoryRoot 'apps\api\.env'
$apiEntryPoint = Join-Path $repositoryRoot 'apps\api\dist\main.js'
if (-not (Test-Path $apiEntryPoint)) {
  throw 'The API production build is missing. Run pnpm --filter api build before starting the server.'
}

if (Test-Path $apiEnvironment) {
  $portLine = [System.IO.File]::ReadAllLines($apiEnvironment) |
    Where-Object { $_ -match '^API_PORT=\d+$' } |
    Select-Object -First 1
  if ($portLine) {
    $apiPort = [int]($portLine -replace '^API_PORT=', '')
  }
}

$existingListener = Get-NetTCPConnection -State Listen -LocalPort $apiPort `
  -ErrorAction SilentlyContinue | Select-Object -First 1
if ($existingListener) {
  throw "Port $apiPort is already in use by PID $($existingListener.OwningProcess). Stop the existing API process before starting this server."
}

$startMessage = "[$(Get-Date -Format o)] Starting AMIR CHAT server."
Write-Output $startMessage
Add-Content -LiteralPath $logFile -Value $startMessage -Encoding UTF8

$dockerVersion = & docker info --format '{{.ServerVersion}}'
if ($LASTEXITCODE -ne 0) {
  throw 'Docker is not ready. Start Docker Desktop, then retry.'
}
Write-Output "Docker is ready (version $dockerVersion)."

& (Join-Path $PSScriptRoot 'Set-LanEndpoint.ps1')
if ($LASTEXITCODE -ne 0) {
  throw "LAN endpoint setup failed (exit code $LASTEXITCODE)."
}

Set-Location $repositoryRoot
$apiStartMessage = "[$(Get-Date -Format o)] Starting API on port $apiPort."
Write-Output "$apiStartMessage Logs: $logFile"
Add-Content -LiteralPath $logFile -Value $apiStartMessage -Encoding UTF8
& pnpm --filter api start:prod >> $logFile 2>&1
if ($LASTEXITCODE -ne 0) {
  throw "The API exited with code $LASTEXITCODE."
}
