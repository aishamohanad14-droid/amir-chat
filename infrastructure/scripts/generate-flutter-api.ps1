$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$spec = Join-Path $root "docs\openapi.yaml"
$output = Join-Path $root "apps\mobile\lib\core\api\generated"

if (-not (Test-Path $spec)) {
  throw "OpenAPI specification not found: $spec"
}
if (-not (Get-Command java -ErrorAction SilentlyContinue)) {
  throw "Java is required to run OpenAPI Generator."
}
if (-not (Get-Command npx -ErrorAction SilentlyContinue)) {
  throw "Node.js/npx is required to run OpenAPI Generator."
}

New-Item -ItemType Directory -Force -Path $output | Out-Null
npx @openapitools/openapi-generator-cli generate `
  -g dart-dio `
  -i $spec `
  -o $output `
  --additional-properties=pubName=amir_chat_api,pubDescription="AMIR CHAT API client",pubVersion=0.1.0
