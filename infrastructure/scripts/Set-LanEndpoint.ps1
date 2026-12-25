$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$routes = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' |
  Sort-Object RouteMetric, InterfaceMetric
$lanAddress = $null

foreach ($route in $routes) {
  $candidate = Get-NetIPAddress -AddressFamily IPv4 `
    -InterfaceIndex $route.InterfaceIndex `
    -AddressState Preferred |
    Where-Object {
      $_.IPAddress -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)'
    } |
    Select-Object -First 1
  if ($candidate) {
    $lanAddress = $candidate.IPAddress
    break
  }
}

if (-not $lanAddress) {
  throw 'No active private IPv4 address was found on a default-route interface.'
}

function Set-EnvironmentValue {
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Value
  )

  $lines = [System.Collections.Generic.List[string]]::new()
  if (Test-Path $Path) {
    [System.IO.File]::ReadAllLines($Path) | ForEach-Object { $lines.Add($_) }
  }
  $prefix = "$Name="
  $index = -1
  for ($lineIndex = 0; $lineIndex -lt $lines.Count; $lineIndex++) {
    if ($lines[$lineIndex].StartsWith($prefix, [StringComparison]::Ordinal)) {
      $index = $lineIndex
      break
    }
  }
  if ($index -ge 0) {
    $lines[$index] = "$prefix$Value"
  } else {
    $lines.Add("$prefix$Value")
  }
  [System.IO.File]::WriteAllLines(
    $Path,
    $lines,
    [System.Text.UTF8Encoding]::new($false)
  )
}

$apiEnvironment = Join-Path $repositoryRoot 'apps\api\.env'
$composeEnvironment = Join-Path $repositoryRoot '.env'
if (-not (Test-Path $apiEnvironment) -or -not (Test-Path $composeEnvironment)) {
  throw 'Both apps\api\.env and the repository .env must exist before setup.'
}

function Get-EnvironmentValue {
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][string]$Name
  )

  $prefix = "$Name="
  foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
    if ($line.StartsWith($prefix, [StringComparison]::Ordinal)) {
      return $line.Substring($prefix.Length).Trim().Trim('"').Trim("'")
    }
  }
  return $null
}

if ((Get-EnvironmentValue -Path $apiEnvironment -Name 'NODE_ENV') -ne 'development') {
  throw 'LAN binding is permitted only when apps\api\.env has NODE_ENV=development.'
}
if ((Get-EnvironmentValue -Path $apiEnvironment -Name 'LIVEKIT_API_KEY') -cne 'devkey' -or
    (Get-EnvironmentValue -Path $apiEnvironment -Name 'LIVEKIT_API_SECRET') -cne 'secret') {
  throw 'The local LiveKit Compose service uses development credentials. Restore the local LiveKit API key and secret before switching to LAN mode.'
}

$liveKitUrl = "ws://${lanAddress}:7880"
Set-EnvironmentValue -Path $apiEnvironment -Name 'API_HOST' -Value '0.0.0.0'
Set-EnvironmentValue -Path $apiEnvironment -Name 'LIVEKIT_URL' -Value $liveKitUrl
Set-EnvironmentValue -Path $apiEnvironment -Name 'TRUST_LOCAL_PROXY' -Value 'false'
Set-EnvironmentValue -Path $composeEnvironment -Name 'LIVEKIT_URL' -Value $liveKitUrl
Set-EnvironmentValue -Path $composeEnvironment -Name 'LIVEKIT_NODE_IP' -Value $lanAddress

$composeFile = Join-Path $repositoryRoot 'infrastructure\docker\compose.yaml'
& docker compose --project-directory $repositoryRoot --env-file $composeEnvironment `
  -f $composeFile up -d postgres redis livekit
if ($LASTEXITCODE -ne 0) {
  throw "Docker Compose could not start the local services (exit code $LASTEXITCODE)."
}

Write-Output "Detected LAN IPv4: ${lanAddress}"
Write-Output "LAN API URL: http://${lanAddress}:3001"
Write-Output "LiveKit URL: ${liveKitUrl}"
Write-Output 'Use the LAN API URL in the mobile app Settings on this network.'
