$ErrorActionPreference = 'Stop'

$cloudflared = Get-Command cloudflared -ErrorAction SilentlyContinue
if (-not $cloudflared) {
  Write-Error @'
cloudflared is not installed.
Install it with:
  winget install --id Cloudflare.cloudflared
Then open a new PowerShell window and run this script again.
'@
  exit 1
}

$apiHealthUrl = 'http://127.0.0.1:3001/api/liveness'
try {
  $health = Invoke-RestMethod -Uri $apiHealthUrl -TimeoutSec 5
  if ($health.status -ne 'ok') {
    throw 'API liveness returned an unexpected response.'
  }
} catch {
  Write-Error 'AMIR CHAT API is not reachable at http://127.0.0.1:3001. Start the API first.'
  exit 1
}

Write-Host 'Starting a temporary Cloudflare Quick Tunnel to the local API.'
Write-Host 'Copy the https://*.trycloudflare.com URL printed by cloudflared into AMIR CHAT Settings.'
Write-Host 'Press Ctrl+C to stop the tunnel. The URL may change on the next run.'
Write-Host 'This tunnel forwards HTTP/WebSocket traffic, not LiveKit UDP media.'
& $cloudflared.Source tunnel --url http://127.0.0.1:3001 --no-autoupdate
exit $LASTEXITCODE
