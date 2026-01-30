# Design Notes

## What This Is

A companion toolkit for OpenClaw that provides:
- HTTPS reverse proxy (Caddy) for LAN access
- Scripts with IPv4/IPv6 private IP validation
- Security guidance

## What This Is Not

- Not a fork of OpenClaw
- Not a container image distribution
- Not a replacement for OpenClaw's own security features

## Why HTTPS Matters

The OpenClaw Control UI uses WebCrypto for device identity. WebCrypto only works in "secure contexts":
- `https://` (any host)
- `http://localhost` or `http://127.0.0.1`

If you access `http://192.168.1.x:18789/`, WebCrypto fails and you need to downgrade to token-only auth.

The solution is HTTPS, even with a self-signed cert. Caddy makes this easy with automatic internal CA.

## Why We Validate Private IPs

Accidentally binding to a public IP is how people end up on Shodan. The scripts auto-detect your LAN IP and refuse to bind to public addresses.

Supported ranges:
- IPv4: RFC 1918 (10.x, 192.168.x, 172.16-31.x)
- IPv6: ULA (fd00::/8) and link-local (fe80::/10)

## Why Caddy

- Automatic TLS with internal CA
- Simple config
- Built-in rate limiting
- Single binary, easy to containerize
