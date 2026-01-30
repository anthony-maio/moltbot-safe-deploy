# Enable HTTPS proxy on LAN
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
Set-Location $RepoRoot

# Helper functions
# IPv4 private ranges: RFC 1918 + CGNAT/Tailscale + loopback + link-local
function Test-PrivateIPv4([string]$ip) {
    # 10.0.0.0/8, 192.168.0.0/16, 172.16.0.0/12
    if ($ip -match '^10\.' -or $ip -match '^192\.168\.' -or $ip -match '^172\.(1[6-9]|2[0-9]|3[0-1])\.') { return $true }
    # 127.0.0.0/8 (loopback)
    if ($ip -match '^127\.') { return $true }
    # 169.254.0.0/16 (link-local)
    if ($ip -match '^169\.254\.') { return $true }
    # 100.64.0.0/10 (CGNAT / Tailscale) - 100.64.x.x to 100.127.x.x
    if ($ip -match '^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.') { return $true }
    return $false
}

# IPv6 private ranges: ULA (fc00::/7) and link-local (fe80::/10)
function Test-PrivateIPv6([string]$ip) {
    # ULA: fc00::/7 - starts with fc or fd
    if ($ip -match '^[fF][cCdD]') { return $true }
    # Link-local: fe80::/10 - first hextet fe80-febf (fe8x, fe9x, feax, febx)
    if ($ip -match '^[fF][eE][89aAbB]') { return $true }
    return $false
}

function Test-PrivateIP([string]$ip) {
    if ($ip -match ':') { return Test-PrivateIPv6 $ip }
    else { return Test-PrivateIPv4 $ip }
}

function Get-PrivateLanIP {
    $v4 = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -and (Test-PrivateIPv4 $_.IPAddress) -and $_.IPAddress -ne '127.0.0.1' } |
        Sort-Object -Property InterfaceMetric |
        Select-Object -First 1
    if ($v4) { return $v4.IPAddress }

    $v6 = Get-NetIPAddress -AddressFamily IPv6 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -and (Test-PrivateIPv6 $_.IPAddress) -and $_.IPAddress -ne '::1' } |
        Sort-Object -Property InterfaceMetric |
        Select-Object -First 1
    if ($v6) { return ($v6.IPAddress -replace '%.*$', '') }

    return $null
}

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

# Ensure .env exists
if (-not (Test-Path ".env")) { Copy-Item ".env.example" ".env" }

# Get current publish addr
$currentAddr = Get-EnvValue "OPENCLAW_PUBLISH_ADDR"
if (-not $currentAddr -or $currentAddr -eq "127.0.0.1") {
    $IP = Get-PrivateLanIP
    if (-not $IP) {
        throw "Could not auto-detect a LAN IP. Set OPENCLAW_PUBLISH_ADDR in .env manually."
    }
    if (-not (Test-PrivateIP $IP)) {
        Write-Host "REFUSING: Detected IP ($IP) is not a private LAN IP." -ForegroundColor Red
        Write-Host "If this is a VPS, use a VPN/tailnet instead."
        exit 1
    }
    if ($IP -match ':') {
        Write-Host "Note: Using IPv6 address. Make sure your LAN clients support IPv6." -ForegroundColor Yellow
    }
    Set-EnvKey "OPENCLAW_PUBLISH_ADDR" $IP
}

# Reload values
$publishAddr = Get-EnvValue "OPENCLAW_PUBLISH_ADDR"
$httpsPort = Get-EnvValue "OPENCLAW_HTTPS_PORT"
if (-not $httpsPort) { $httpsPort = "8443" }
$gatewayHost = Get-EnvValue "OPENCLAW_GATEWAY_HOST"
if (-not $gatewayHost) { $gatewayHost = "host.docker.internal" }
$gatewayPort = Get-EnvValue "OPENCLAW_GATEWAY_PORT"
if (-not $gatewayPort) { $gatewayPort = "18789" }

Write-Host "Starting HTTPS reverse-proxy (Caddy) on: https://${publishAddr}:${httpsPort}/" -ForegroundColor Green
Write-Host ""
Write-Host "You will get a certificate warning unless you trust the local CA."
Write-Host "Proceeding anyway still yields an HTTPS origin (WebCrypto works)."
Write-Host ""
Write-Host "Proxying to OpenClaw gateway at: ${gatewayHost}:${gatewayPort}"

docker compose -f compose.caddy.yml up -d --force-recreate
