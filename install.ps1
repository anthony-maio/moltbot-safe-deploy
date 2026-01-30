param(
  [switch]$Lan,
  [switch]$Https,
  [switch]$LocalHttps,
  [switch]$Build
)

$ErrorActionPreference = "Stop"

function Test-CommandExists($name) {
  if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
    throw "Required command not found: $name"
  }
}

function New-HexToken([int]$bytes = 32) {
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $buf = New-Object byte[] $bytes
  $rng.GetBytes($buf)
  -join ($buf | ForEach-Object { $_.ToString("x2") })
}

function Test-PrivateIPv4([string]$ip) {
  return ($ip -match '^10\.' -or $ip -match '^192\.168\.' -or $ip -match '^172\.(1[6-9]|2[0-9]|3[0-1])\.')
}

function Test-PrivateIPv6([string]$ip) {
  # ULA: fc00::/7 means fc or fd prefix
  # Link-local: fe80::/10
  return ($ip -match '^[fF][cCdD]' -or $ip -match '^[fF][eE]80')
}

function Test-PrivateIP([string]$ip) {
  if ($ip -match ':') {
    return Test-PrivateIPv6 $ip
  } else {
    return Test-PrivateIPv4 $ip
  }
}

function Get-AnyIPv4() {
  # Returns the first non-loopback IPv4 (may be public or private)
  $candidates = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
      $_.IPAddress -and $_.IPAddress -ne '127.0.0.1'
    } |
    Sort-Object -Property InterfaceMetric

  if ($candidates -and $candidates.Count -ge 1) {
    return $candidates[0].IPAddress
  }
  return $null
}

function Get-PrivateIPv4() {
  $candidates = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
      $_.IPAddress -and (Test-PrivateIPv4 $_.IPAddress) -and $_.IPAddress -ne '127.0.0.1'
    } |
    Sort-Object -Property InterfaceMetric

  if ($candidates -and $candidates.Count -ge 1) {
    return $candidates[0].IPAddress
  }
  return $null
}

function Get-PrivateIPv6() {
  # Get ULA (fd prefixed) or link-local (fe80) addresses
  $candidates = Get-NetIPAddress -AddressFamily IPv6 -ErrorAction SilentlyContinue |
    Where-Object {
      $_.IPAddress -and (Test-PrivateIPv6 $_.IPAddress) -and $_.IPAddress -ne '::1'
    } |
    Sort-Object -Property InterfaceMetric

  if ($candidates -and $candidates.Count -ge 1) {
    # Strip zone ID if present (e.g., fe80::1%12 -> fe80::1)
    $ip = $candidates[0].IPAddress -replace '%.*$', ''
    return $ip
  }
  return $null
}

function Get-PrivateLanIP() {
  # Try IPv4 first, fall back to IPv6
  $ip = Get-PrivateIPv4
  if ($ip) { return $ip }

  $ip = Get-PrivateIPv6
  if ($ip) {
    Write-Host "Note: Using IPv6 address. Make sure your LAN clients support IPv6." -ForegroundColor Yellow
    return $ip
  }

  return $null
}

function Initialize-EnvFile($repoRoot) {
  $envFile = Join-Path $repoRoot '.env'
  $example = Join-Path $repoRoot '.env.example'
  if (-not (Test-Path $envFile)) {
    Copy-Item $example $envFile
  }
  return $envFile
}

function Set-EnvKey($envFile, $key, $value) {
  $lines = @()
  if (Test-Path $envFile) {
    $lines = Get-Content $envFile -ErrorAction SilentlyContinue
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
  Set-Content -Path $envFile -Value $out -Encoding UTF8
}

# --- Main ---
$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $repoRoot

Test-CommandExists 'docker'

try { docker info | Out-Null } catch { throw "Docker daemon not running / not accessible." }
try { docker compose version | Out-Null } catch { throw "docker compose v2 is required." }

# Persistence folders in-project (works uniformly on Windows/Mac/Linux)
New-Item -ItemType Directory -Force -Path (Join-Path $repoRoot 'data\clawdbot') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $repoRoot 'data\clawd') | Out-Null

$envFile = Initialize-EnvFile $repoRoot

# Ensure token exists
$envText = Get-Content $envFile -Raw
if ($envText -notmatch '^CLAWDBOT_GATEWAY_TOKEN=.+$') {
  Set-EnvKey $envFile 'CLAWDBOT_GATEWAY_TOKEN' (New-HexToken 32)
}

# Safe default bind (loopback) unless LAN is explicitly requested
if ($LocalHttps) {
  # LocalHttps: HTTPS but localhost only (for WebCrypto without LAN exposure)
  Set-EnvKey $envFile 'MOLTBOT_PUBLISH_ADDR' '127.0.0.1'
} elseif ($Lan -or $Https) {
  $ip = Get-PrivateLanIP
  if (-not $ip) {
    # Check if we found any IP at all (might be public)
    $anyIp = Get-AnyIPv4
    if ($anyIp -and -not (Test-PrivateIP $anyIp)) {
      Write-Host ""
      Write-Host "REFUSING: Detected IP does not look like a private LAN IP: $anyIp" -ForegroundColor Red
      Write-Host ""
      Write-Host "Binding the gateway port to a public interface is how people end up on Shodan." -ForegroundColor Yellow
      Write-Host "If this is a VPS and you really need remote access, use HTTPS (.\enable-https.ps1)" -ForegroundColor Yellow
      Write-Host "or a VPN/tailnet (preferred)." -ForegroundColor Yellow
      Write-Host ""
      throw "Refusing to bind to public IP. Use a VPN or set MOLTBOT_PUBLISH_ADDR manually in .env if you really mean it."
    }
    throw "Could not detect a private LAN IP (tried IPv4 and IPv6). Set MOLTBOT_PUBLISH_ADDR in .env manually."
  }
  Set-EnvKey $envFile 'MOLTBOT_PUBLISH_ADDR' $ip
} else {
  Set-EnvKey $envFile 'MOLTBOT_PUBLISH_ADDR' '127.0.0.1'
}

if ($Build) {
  Write-Host "[1/4] Building local image..."
  docker compose -f compose.yml build --pull
} else {
  Write-Host "[1/4] Pulling pre-built image from Docker Hub..."
  docker compose -f compose.yml pull moltbot
}

# Onboarding if config missing
$configPath = Join-Path $repoRoot 'data\clawdbot\moltbot.json'
if (-not (Test-Path $configPath)) {
  Write-Host "[2/4] First run: launching Moltbot onboarding wizard..."
  docker compose -f compose.yml run --rm --entrypoint "node dist/index.js onboard" moltbot
} else {
  Write-Host "[2/4] Config already present: $configPath"
}

Write-Host "[3/4] Starting gateway..."
if ($Https -or $LocalHttps) {
  docker compose -f compose.yml -f compose.https.yml up -d --force-recreate
} else {
  docker compose -f compose.yml up -d --force-recreate moltbot
}

# Read token for printing
$token = (Get-Content $envFile | Where-Object { $_ -match '^CLAWDBOT_GATEWAY_TOKEN=' }) -replace '^CLAWDBOT_GATEWAY_TOKEN=', ''
$publish = (Get-Content $envFile | Where-Object { $_ -match '^MOLTBOT_PUBLISH_ADDR=' }) -replace '^MOLTBOT_PUBLISH_ADDR=', ''
$httpPort = (Get-Content $envFile | Where-Object { $_ -match '^MOLTBOT_HTTP_PORT=' }) -replace '^MOLTBOT_HTTP_PORT=', ''
if (-not $httpPort) { $httpPort = '18789' }
$httpsPort = (Get-Content $envFile | Where-Object { $_ -match '^MOLTBOT_HTTPS_PORT=' }) -replace '^MOLTBOT_HTTPS_PORT=', ''
if (-not $httpsPort) { $httpsPort = '8443' }

Write-Host "[4/4] Done."
Write-Host ""
if ($LocalHttps) {
  Write-Host "Local HTTPS Control UI: https://127.0.0.1:${httpsPort}/"
  Write-Host "(Expect a certificate warning unless you trust the local CA.)"
  Write-Host "This gives you a secure context (WebCrypto works) without LAN exposure."
} elseif ($Https) {
  Write-Host "HTTPS Control UI: https://${publish}:${httpsPort}/"
  Write-Host "(Expect a certificate warning unless you trust the local CA.)"
} else {
  Write-Host "Local Control UI: http://127.0.0.1:${httpPort}/"
  if ($Lan) {
    Write-Host "LAN URL:          http://${publish}:${httpPort}/"
  }
}
Write-Host ""
Write-Host "Gateway token (required):"
Write-Host "  $token"
Write-Host ""
Write-Host "Logs: docker compose logs -f moltbot"
