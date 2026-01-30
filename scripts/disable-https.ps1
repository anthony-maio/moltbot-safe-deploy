# Stop the Caddy HTTPS proxy
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
Set-Location $RepoRoot

Write-Host "Stopping Caddy HTTPS proxy..."
docker compose -f compose.caddy.yml down

$gatewayPort = "18789"
if (Test-Path ".env") {
    $line = Get-Content ".env" | Where-Object { $_ -match "^OPENCLAW_GATEWAY_PORT=" }
    if ($line) { $gatewayPort = $line -replace "^OPENCLAW_GATEWAY_PORT=", "" }
}

Write-Host "Done. Access OpenClaw directly at http://127.0.0.1:${gatewayPort}/"
