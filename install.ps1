# OpenClaw Hardening Companion - Quick Install (Windows)
#
# This sets up the Caddy HTTPS proxy for your OpenClaw installation.
# Prerequisites: OpenClaw installed and running, Docker Desktop available.

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

Write-Host "OpenClaw Hardening Companion - Setup" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Check Docker
try {
    docker info 2>&1 | Out-Null
} catch {
    Write-Host "ERROR: Docker is not running or not installed." -ForegroundColor Red
    Write-Host "Install and start Docker Desktop first."
    exit 1
}

# Create .env if needed
if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created .env from template."
}

# Helper functions
function Test-PrivateIPv4([string]$ip) {
    return ($ip -match '^10\.' -or $ip -match '^192\.168\.' -or $ip -match '^172\.(1[6-9]|2[0-9]|3[0-1])\.')
}

function Test-PrivateIPv6([string]$ip) {
    return ($ip -match '^[fF][cCdD]' -or $ip -match '^[fF][eE]80')
}

function Get-PrivateLanIP {
    # Try IPv4 first
    $v4 = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -and (Test-PrivateIPv4 $_.IPAddress) -and $_.IPAddress -ne '127.0.0.1' } |
        Sort-Object -Property InterfaceMetric |
        Select-Object -First 1

    if ($v4) { return $v4.IPAddress }

    # Fall back to IPv6
    $v6 = Get-NetIPAddress -AddressFamily IPv6 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -and (Test-PrivateIPv6 $_.IPAddress) -and $_.IPAddress -ne '::1' } |
        Sort-Object -Property InterfaceMetric |
        Select-Object -First 1

    if ($v6) {
        $ip = $v6.IPAddress -replace '%.*$', ''
        return $ip
    }

    return $null
}

function Set-EnvKey($key, $value) {
    $lines = @()
    if (Test-Path ".env") {
        $lines = Get-Content ".env" -ErrorAction SilentlyContinue
    }
    $found = $false
    $out = $lines | ForEach-Object {
        if ($_ -match "^$([Regex]::Escape($key))=") {
            $found = $true
            "$key=$value"
        } else {
            $_
        }
    }
    if (-not $found) { $out += "$key=$value" }
    Set-Content -Path ".env" -Value $out -Encoding UTF8
}

# Detect LAN IP
Write-Host "Detecting LAN IP..."
$IP = Get-PrivateLanIP

if (-not $IP) {
    Write-Host "Could not auto-detect LAN IP. Using localhost only."
    $IP = "127.0.0.1"
} else {
    Write-Host "Detected LAN IP: $IP"
}

Set-EnvKey "OPENCLAW_PUBLISH_ADDR" $IP

# Check if OpenClaw is running
Write-Host ""
Write-Host "Checking for OpenClaw gateway..."
try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:18789/" -TimeoutSec 2 -ErrorAction SilentlyContinue
    Write-Host "Found OpenClaw gateway at 127.0.0.1:18789"
    Set-EnvKey "OPENCLAW_GATEWAY_HOST" "host.docker.internal"
} catch {
    $containers = docker ps --format '{{.Names}}' 2>$null
    if ($containers -match "openclaw") {
        Write-Host "Found OpenClaw Docker container"
        Set-EnvKey "OPENCLAW_GATEWAY_HOST" "openclaw-gateway"
    } else {
        Write-Host "WARNING: Could not detect running OpenClaw gateway." -ForegroundColor Yellow
        Write-Host "Make sure OpenClaw is running before using the HTTPS proxy."
        Set-EnvKey "OPENCLAW_GATEWAY_HOST" "host.docker.internal"
    }
}

# Read port from .env
$httpsPort = "8443"
$envContent = Get-Content ".env" -ErrorAction SilentlyContinue
$portLine = $envContent | Where-Object { $_ -match "^OPENCLAW_HTTPS_PORT=" }
if ($portLine) {
    $httpsPort = $portLine -replace "^OPENCLAW_HTTPS_PORT=", ""
}

Write-Host ""
Write-Host "Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "To start the HTTPS proxy:"
Write-Host "  .\scripts\enable-https.ps1" -ForegroundColor Yellow
Write-Host ""
Write-Host "Then access OpenClaw at:"
if ($IP -eq "127.0.0.1") {
    Write-Host "  https://127.0.0.1:$httpsPort/" -ForegroundColor Cyan
} else {
    Write-Host "  https://${IP}:$httpsPort/" -ForegroundColor Cyan
}
Write-Host ""
Write-Host "You'll get a certificate warning (expected). After proceeding, WebCrypto works."
