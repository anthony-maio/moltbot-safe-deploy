# Enable HTTPS proxy on localhost only (no LAN exposure)
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
Set-Location $RepoRoot

function Set-EnvKey($key, $value) {
    $envFile = ".env"
    if (-not (Test-Path $envFile)) { Copy-Item ".env.example" $envFile }
    $lines = Get-Content $envFile -ErrorAction SilentlyContinue
    $found = $false
    $out = $lines | ForEach-Object {
        if ($_ -match "^$([Regex]::Escape($key))=") { $found = $true; "$key=$value" }
        else { $_ }
    }
    if (-not $found) { $out += "$key=$value" }
    Set-Content -Path $envFile -Value $out -Encoding UTF8
}

function Get-EnvValue($key) {
    if (-not (Test-Path ".env")) { return $null }
    $line = Get-Content ".env" | Where-Object { $_ -match "^$([Regex]::Escape($key))=" }
    if ($line) { return $line -replace "^$([Regex]::Escape($key))=", "" }
    return $null
}

# Check Docker
try { docker info 2>&1 | Out-Null }
catch { throw "Docker is not running" }

# Ensure .env exists and force localhost
if (-not (Test-Path ".env")) { Copy-Item ".env.example" ".env" }
Set-EnvKey "OPENCLAW_PUBLISH_ADDR" "127.0.0.1"

$httpsPort = Get-EnvValue "OPENCLAW_HTTPS_PORT"
if (-not $httpsPort) { $httpsPort = "8443" }
$gatewayHost = Get-EnvValue "OPENCLAW_GATEWAY_HOST"
if (-not $gatewayHost) { $gatewayHost = "host.docker.internal" }
$gatewayPort = Get-EnvValue "OPENCLAW_GATEWAY_PORT"
if (-not $gatewayPort) { $gatewayPort = "18789" }

Write-Host "Starting HTTPS reverse-proxy (Caddy) on localhost only: https://127.0.0.1:${httpsPort}/" -ForegroundColor Green
Write-Host ""
Write-Host "This gives you a secure context (WebCrypto works) without LAN exposure."
Write-Host "You will get a certificate warning unless you trust the local CA."
Write-Host ""
Write-Host "Proxying to OpenClaw gateway at: ${gatewayHost}:${gatewayPort}"

docker compose -f compose.caddy.yml up -d --force-recreate
