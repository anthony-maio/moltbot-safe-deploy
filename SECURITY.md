# Security Policy

## Scope

This repository provides a Caddy HTTPS proxy and convenience scripts for OpenClaw.

**In-scope:**
- Bugs in our scripts that could cause accidental public exposure
- Misconfigurations in our Caddy setup
- Issues with our IP validation logic

**Out-of-scope (handled by OpenClaw):**
- OpenClaw application vulnerabilities
- Prompt injection / model behavior
- OpenClaw's own auth mechanisms

## Responsible Disclosure

If you find a security issue in this toolkit:

1. Do not open a public issue with exploit details
2. Contact: anthony@making-minds.ai
3. Include:
   - OS and Docker version
   - Exact commands run
   - What you expected vs what happened

## Security Design

1. **Private IP validation** - Scripts refuse to bind to public IPs
2. **HTTPS by default** - Caddy provides TLS termination
3. **Rate limiting** - 100 req/10s per IP to slow brute-force
4. **Security headers** - X-Frame-Options, X-Content-Type-Options, etc.
