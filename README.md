# OpenClaw Hardening Companion

This is a companion toolkit for [OpenClaw](https://github.com/openclaw/openclaw) that provides:

- **HTTPS reverse proxy** (Caddy) for LAN access with proper TLS
- **LAN access scripts** with IPv4/IPv6 private IP validation (refuses to bind to public IPs)
- **Security checklist** for people who want to expose their gateway beyond localhost

OpenClaw v2026.1.29 made significant security improvements (auth required, fail-closed defaults, mDNS minimal disclosure), but there are still ways to shoot yourself in the foot when enabling remote access. This toolkit helps you do it safely.

## Who This Is For

- You've installed OpenClaw via `install.sh` or Docker
- You want to access the Control UI from another device on your LAN
- You want HTTPS so WebCrypto/device identity works properly
- You don't want to accidentally expose your gateway to the internet

If you're only using OpenClaw from `localhost`, you probably don't need this.

## Quick Start

```bash
git clone https://github.com/anthony-maio/openclaw-hardening.git
cd openclaw-hardening

# Start Caddy HTTPS proxy in front of your running OpenClaw gateway
./scripts/enable-https.sh
```

Then open `https://<your-lan-ip>:8443/` - you'll get a certificate warning (expected with self-signed), but after proceeding you have a secure context.

## What's Included

### HTTPS Reverse Proxy (Caddy)

Caddy sits in front of your OpenClaw gateway and provides:
- TLS termination with auto-generated certificates
- Rate limiting (100 req/10s per IP)
- Security headers (X-Frame-Options, CSP, etc.)

Works with both Docker and native OpenClaw installs.

### LAN Access Scripts

| Script | What it does |
|--------|--------------|
| `scripts/enable-https.sh` | Start Caddy HTTPS proxy on your LAN IP |
| `scripts/enable-local-https.sh` | HTTPS on localhost only (for WebCrypto without LAN exposure) |
| `scripts/enable-lan.sh` | Plain HTTP on LAN (not recommended, but available) |
| `scripts/disable-https.sh` | Stop the Caddy proxy |

All scripts auto-detect your LAN IP (IPv4 or IPv6) and **refuse to bind to public IPs**. If you're on a VPS with only a public IP, the scripts will tell you to use a VPN/tailnet instead.

### Windows PowerShell Equivalents

```powershell
powershell -ExecutionPolicy Bypass -File .\enable-https.ps1
powershell -ExecutionPolicy Bypass -File .\enable-local-https.ps1
powershell -ExecutionPolicy Bypass -File .\enable-lan.ps1
```

## Setup

### Prerequisites

- OpenClaw installed and running (`openclaw gateway` or via Docker)
- Docker (for the Caddy proxy container)
- Your gateway token (from OpenClaw's `.env` or onboarding output)

### Configuration

Copy the example env file and set your gateway details:

```bash
cp .env.example .env
```

Edit `.env`:
```bash
# Your OpenClaw gateway token
OPENCLAW_GATEWAY_TOKEN=your-token-here

# Where your gateway is running (default: localhost:18789)
OPENCLAW_GATEWAY_HOST=127.0.0.1
OPENCLAW_GATEWAY_PORT=18789

# HTTPS proxy port (what you'll connect to)
OPENCLAW_HTTPS_PORT=8443
```

### If Using OpenClaw's Docker Setup

If you're running OpenClaw via their `docker-setup.sh`, your gateway is already in a container. The Caddy proxy will connect to it via Docker networking.

Add to your `.env`:
```bash
OPENCLAW_GATEWAY_HOST=openclaw-gateway
```

And use the Docker network compose override:
```bash
docker compose -f compose.caddy.yml -f compose.caddy-docker.yml up -d
```

### If Using Native OpenClaw Install

If you're running `openclaw gateway` directly on your host, Caddy connects to localhost:

```bash
OPENCLAW_GATEWAY_HOST=127.0.0.1
./scripts/enable-https.sh
```

## Trusting the Local CA (Optional)

Caddy generates a local CA for TLS. To get rid of browser warnings:

**macOS:**
```bash
docker compose -f compose.caddy.yml exec caddy cat /data/caddy/pki/authorities/local/root.crt > caddy-root-ca.crt
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain caddy-root-ca.crt
```

**Windows (Admin PowerShell):**
```powershell
docker compose -f compose.caddy.yml exec caddy cat /data/caddy/pki/authorities/local/root.crt > caddy-root-ca.crt
Import-Certificate -FilePath caddy-root-ca.crt -CertStoreLocation Cert:\LocalMachine\Root
```

**Linux (Debian/Ubuntu):**
```bash
docker compose -f compose.caddy.yml exec caddy cat /data/caddy/pki/authorities/local/root.crt | sudo tee /usr/local/share/ca-certificates/caddy-local.crt
sudo update-ca-certificates
```

**Firefox** uses its own cert store: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import.

## Security Checklist

Before exposing your OpenClaw gateway beyond localhost:

- [ ] **Gateway token is set** - OpenClaw v2026.1.29+ requires this, but double-check your `.env`
- [ ] **Binding to private IP only** - Our scripts enforce this, but if you're doing it manually, don't bind to 0.0.0.0
- [ ] **Using HTTPS** - Plain HTTP on LAN breaks WebCrypto and exposes your token to network sniffing
- [ ] **Firewall rules** - Even on a home LAN, consider limiting which devices can reach the proxy port
- [ ] **mDNS disabled** - OpenClaw v2026.1.29+ defaults to minimal disclosure, but verify with `openclaw config get gateway.mdns`
- [ ] **No public exposure** - If you need remote access, use a VPN/tailnet, not port forwarding

## Why Plain HTTP on LAN Is Bad

The OpenClaw Control UI uses WebCrypto for device identity. WebCrypto only works in "secure contexts":
- `https://` (any host)
- `http://localhost` or `http://127.0.0.1`

If you access `http://192.168.1.x:18789/`, WebCrypto fails and you have to downgrade to token-only auth. This is less secure and OpenClaw will warn you about it.

The solution is HTTPS, even with a self-signed cert. That's what this toolkit provides.

## IPv6 Support

The LAN scripts detect both IPv4 and IPv6 addresses:
- IPv4: RFC 1918 private ranges (10.x, 192.168.x, 172.16-31.x), loopback (127.x), link-local (169.254.x)
- IPv4: CGNAT/Tailscale range (100.64-127.x) - so Tailscale users won't get false "public IP" warnings
- IPv6: ULA (fc00::/7, i.e. fc00::-fdff::) and link-local (fe80::/10, i.e. fe80::-febf::)

If your network prefers IPv6, the scripts will use it automatically. Public IPv6 addresses are refused just like public IPv4.

## What This Doesn't Do

- **Not a fork** - We don't modify OpenClaw's code
- **Not a container image** - You install OpenClaw yourself; we just provide the HTTPS proxy
- **Not a firewall** - You're responsible for your network security
- **Not protection against prompt injection** - That's an application-level concern

## References

- [OpenClaw Docker docs](https://docs.openclaw.ai/install/docker)
- [OpenClaw Security docs](https://docs.openclaw.ai/gateway/security)
- [OpenClaw Control UI docs](https://docs.openclaw.ai/web/control-ui)

## Author

- Anthony D. Maio
- [LinkedIn](https://www.linkedin.com/in/anthony-maio) | [GitHub](https://github.com/anthony-maio) | [Portfolio](https://making-minds.ai)
