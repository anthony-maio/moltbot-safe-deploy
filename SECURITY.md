# Security Policy

## Scope

This repository provides Docker Compose + install scripts that run Moltbot using the official Moltbot container image.

We consider the following in-scope:
- accidental network exposure caused by our compose/scripts defaults
- secrets leakage caused by our compose/scripts defaults
- file-permission mistakes our scripts introduce

We consider the following out-of-scope (handled by upstream Moltbot):
- Moltbot application vulnerabilities
- upstream container image vulnerabilities
- prompt injection / model behavior

## Responsible disclosure

If you believe the scripts or compose files in this repo create a security issue:

1) Do not open a public issue with secrets.
2) Contact: anthony@making-minds.ai
3) Provide:
   - OS (Linux/macOS/Windows)
   - Docker version
   - exact commands run
   - the relevant files (compose.yml, .env *without token*)

## Hardening notes

1) Network exposure
- Default is loopback-only.
- LAN is explicit opt-in.
- We refuse binding to non-private IPv4s by default.

2) Reverse proxies
If you put nginx/Caddy/Traefik *outside* Docker in front of the gateway, read upstream’s trusted proxy guidance and do not forward Tailscale identity headers.

3) Sandboxing
Moltbot’s agent sandboxing can require Docker socket access. Treat that as “root equivalent” and avoid unless you understand the tradeoff.
