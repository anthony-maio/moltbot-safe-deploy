$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $repoRoot

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw "docker not found" }

$configPath = Join-Path $repoRoot 'data\clawdbot\moltbot.json'
if (-not (Test-Path $configPath)) { throw "Config not found: $configPath. Run install.ps1 first." }

Write-Host "ENABLING INSECURE HTTP CONTROL UI (token-only)..."
Write-Host "This disables device identity + pairing for the Control UI. Use only if you trust the network."
Write-Host ""

# Uses our mounted helper tool inside the container.
docker compose -f compose.yml run --rm --entrypoint "node /opt/moltbot-safe-tools/configure.js set gateway.controlUi.allowInsecureAuth true" moltbot

docker compose -f compose.yml up -d --force-recreate moltbot
