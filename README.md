# Moltbot Safe Deploy

This repository is a public work intended to help combat the epidemic of insecure MoltBot instances exposed to the Internet.  MoltBot is a very powerful, and cool tool but if you do not read the documentation or skip through their onboarding process and willy-nilly start enabling external access you *WILL* eventually be the victim of a bad actor.  I can tell you that the information on these open instances is freely available on the clear and dark web and just about anyone who wants to look for them.

*So I built this -  it is simply a Docker wrapper around Moltbot.*

It is **not** an official Moltbot project and it does **not** modify Moltbot’s code. It uses the official Moltbot container image (`ghcr.io/moltbot/moltbot`) as the base and layers:

- safer networking defaults (no accidental LAN/public exposure)
- a one-command installer for macOS/Linux and Windows
- build-time, baked-in OS dependencies for common Skills (no “install stuff inside the running container”)
- small hardening defaults (non-root, drop caps, no-new-privileges, mDNS off, canvas host off)
- convenience scripts for LAN / HTTPS

If your users are going to run Moltbot anyway, the goal here is to make the safe path the easiest path.  If you know what you're doing with regards to your own network security, you can pass on this.

_This is a saf*ER* setup than most users have on their own - it is NOT AIRTIGHT because I am just putting some basic netsec best practices around moltbot - there are still plenty of ways to shoot yourself in the foot otherwise_

## Quick Start (for people who know Docker)

```bash
git clone https://github.com/anthony-maio/moltbot-safe-deploy.git
cd moltbot-safe-deploy

# Create data dirs and .env with random token
mkdir -p data/clawdbot data/clawd
cp .env.example .env
echo "CLAWDBOT_GATEWAY_TOKEN=$(openssl rand -hex 32)" >> .env

# Pull and run
docker compose pull
docker compose run --rm --entrypoint "node dist/index.js onboard" moltbot
docker compose up -d

# Access at http://127.0.0.1:18789/
```

The image `amaio21/moltbot-safe` is rebuilt weekly to pick up upstream security updates.

To build locally instead (if you want to customize `MOLTBOT_APT_PACKAGES` or don't trust my image):
```bash
docker compose build --pull
docker compose up -d
```

## Quick Start For the Non-Technical 

### macOS / Linux

1) Install Docker Desktop (or Docker Engine) and make sure it’s running. I'm hoping you know how to do this.

2) Download this repo as a ZIP and unzip it. There's a green button. Or git clone.

3) In the unzipped folder, run:

```bash
./scripts/install.sh
```

Then open:

- http://127.0.0.1:18789/

The token is printed by the installer and stored in `.env`.

### Windows

1) Install Docker Desktop and make sure it’s running. Sorry, it's not free. Sorry, you need Windows Subsystem for Linux.

2) Download the repo as a ZIP and unzip it. Or clone.

3) Open PowerShell in the unzipped folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Then open:

- http://127.0.0.1:18789/

## LAN access : *DEFAULT IS OFF*

Default is **loopback-only** (safe). To access from another device on your home network:

Option A (recommended): HTTPS reverse-proxy on LAN

- macOS/Linux:
  ```bash
  ./scripts/enable-https.sh
  ```
- Windows:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\enable-https.ps1
  ```

Open:
- `https://<your-lan-ip>:8443/`

Expect a certificate warning unless you trust the local CA. After proceeding, the origin is HTTPS and the Control UI can use WebCrypto/device identity.

### Trusting the Local CA (optional)

If you want to get rid of the certificate warning, you need to trust Caddy's local CA. Here's how:

**macOS:**
```bash
# Export the CA cert from the running Caddy container
docker compose exec caddy cat /data/caddy/pki/authorities/local/root.crt > caddy-root-ca.crt
# Add to system keychain
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain caddy-root-ca.crt
```

**Windows:**
```powershell
# Export the CA cert from the running Caddy container
docker compose exec caddy cat /data/caddy/pki/authorities/local/root.crt > caddy-root-ca.crt
# Import to trusted root store (run PowerShell as Admin)
Import-Certificate -FilePath caddy-root-ca.crt -CertStoreLocation Cert:\LocalMachine\Root
```

**Linux (Debian/Ubuntu):**
```bash
docker compose exec caddy cat /data/caddy/pki/authorities/local/root.crt | sudo tee /usr/local/share/ca-certificates/caddy-local.crt
sudo update-ca-certificates
```

**Firefox** (all platforms): Firefox uses its own cert store. Go to Settings > Privacy & Security > Certificates > View Certificates > Authorities > Import, then select the exported `caddy-root-ca.crt`.

After trusting the CA, restart your browser. The certificate warning should be gone.

Option B (not so recommended): plain HTTP on LAN

- macOS/Linux:
  ```bash
  ./scripts/enable-lan.sh
  ```
- Windows:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\enable-lan.ps1
  ```

If the UI fails to connect over `http://<lan-ip>`, Moltbot's docs explain why (non-secure context blocks WebCrypto). In that case you must either:
- use HTTPS (recommended), or
- downgrade to "token-only" insecure auth:
  - macOS/Linux:
    ```bash
    ./scripts/enable-insecure-http-ui.sh
    ```
  - Windows:
    ```powershell
    powershell -ExecutionPolicy Bypass -File .\enable-insecure-http-ui.ps1
    ```

Option C: Local-only HTTPS (for WebCrypto without LAN exposure)

If you just need a secure context for WebCrypto but don't need LAN access, you can run HTTPS on localhost only:

- macOS/Linux:
  ```bash
  ./scripts/enable-local-https.sh
  ```
- Windows:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\enable-local-https.ps1
  ```

This gives you `https://127.0.0.1:8443/` - HTTPS benefits without exposing anything to your network.

## WHAT ARE OUR "BEST PRACTICES"?

### 1) We do not fork Moltbot

We do **not** clone Moltbot at build time and we do **not** vendor its source.

Reasons:
- cloning in Dockerfiles is nondeterministic unless pinned to an exact commit and verified
- it increases supply-chain and troubleshooting complexity
- it makes users suspicious (“is this a Trojan fork?”)

Instead, we use the official Moltbot image as the base. This is for transparency and also I don't really want to step on that project's toes like that.

### 2) Safe networking is host-side, not “bind 127.0.0.1 inside the container”

A common mistake is binding the process to `127.0.0.1` *inside* the container and assuming Docker will still publish the port.

In most Docker setups, the right pattern is:
- inside the container: listen on a routable interface (Moltbot uses `bind=lan` in Docker contexts)
- on the host: publish the port only on loopback by default (`127.0.0.1:18789:18789`)

This repo makes the **host publish address** the guardrail:
- default: `MOLTBOT_PUBLISH_ADDR=127.0.0.1`
- LAN requires an explicit opt-in (and we refuse public IPs by default)
- If you know what you are doing, we provide scripts and tools to optionally make the system more accessible at the expense of security, but we require you to opt-in.

### 3) Auth is mandatory, always

The installer generates a random token and stores it in `.env`.

Even if you keep the gateway loopback-only, token auth reduces blast radius if you later add a proxy/tunnel or you have local malware.  This is a fundamental.

### 4) We disable extra surfaces by default

- mDNS/Bonjour discovery is disabled (`CLAWDBOT_DISABLE_BONJOUR=1`) to reduce local recon.
- Canvas host is disabled (`CLAWDBOT_SKIP_CANVAS_HOST=1`) to avoid exposing another HTTP server unless you need it.

You can re-enable these deliberately.  The first one is likely not a big deal if you are on a secure LAN.  The second... well, like I said, only if you need it - least exposure is the principle.

### 5) Skills dependencies are installed at build time

Installing `ffmpeg`, `python3`, etc. *inside a running container* is an anti-pattern, not to get into container design but that kind of thing may be convenient in some ways, fragile in others, but either way, this isn't for security - it's just for stability because I'm a nice guy.

This repo bakes a minimal set of common dependencies at build time (via `MOLTBOT_APT_PACKAGES`). This avoids “it worked yesterday, then I restarted Docker and now it’s broken” failure modes.

### 6) Container hardening defaults

The gateway runs as UID 1000 (`node`) and we add:
- `no-new-privileges:true`
- `cap_drop: [ALL]`

These should not break normal gateway operation.  Note if you are running on a NAS or something you are going to want to check your user ids.  Don't run it as root if you can avoid it but that's for all things root.

## File layout (self-contained persistence)

Everything persists under `./data/` inside this project folder:

- `./data/clawdbot/`  → mounted to `/home/node/.clawdbot`
- `./data/clawd/`     → mounted to `/home/node/clawd`

This makes Windows/macOS installs less fragile than relying on home-directory bind mounts.  Especially with effing OneDrive man, that can just be a nightmare - so you can install your skills and they will persist, your config persists, basic stuff.

## Operations

Start/stop:

```bash
./scripts/up.sh
./scripts/down.sh
./scripts/logs.sh
```

Security audit (beta):

```bash
./scripts/security-audit.sh
# or deeper probe
./scripts/security-audit.sh --deep
```

Update Moltbot (by updating this wrapper):

```bash
docker compose build --pull
docker compose up -d --force-recreate
```

## Script Reference

| Script | Windows Equivalent | What it does |
|--------|-------------------|--------------|
| `scripts/install.sh` | `install.ps1` | Initial setup: pulls image (or `--build` to build locally), runs onboarding, starts gateway on localhost |
| `scripts/up.sh` | — | Start the gateway (localhost-only by default) |
| `scripts/down.sh` | — | Stop the gateway |
| `scripts/logs.sh` | — | Tail gateway logs |
| `scripts/enable-lan.sh` | `enable-lan.ps1` | Bind to LAN IP (plain HTTP) - requires opt-in |
| `scripts/enable-https.sh` | `enable-https.ps1` | Start Caddy reverse proxy on LAN with HTTPS |
| `scripts/enable-local-https.sh` | `enable-local-https.ps1` | HTTPS on localhost only (for WebCrypto without LAN exposure) |
| `scripts/enable-insecure-http-ui.sh` | `enable-insecure-http-ui.ps1` | Downgrade auth to token-only (for HTTP on LAN when WebCrypto fails) |
| `scripts/disable-https.sh` | — | Stop Caddy, revert to HTTP-only |
| `scripts/security-audit.sh` | — | Run Moltbot's built-in security audit |

The shell scripts work on macOS and Linux. Windows equivalents call into `install.ps1` with flags.

## Threat model (practical)

This package is designed around 3 realities:

1) Moltbot is powerful (it can run tools, store credentials, access channels).
2) Many “quick start” deployments accidentally expose it to networks it was never meant to trust.
3) Although the author has made improvements with a very thorough onboarding process and there are extensive docs, I can tell from looking at the Internet that people are not reading them or not understanding them.

Primary risks this wrapper is designed to reduce:

- Accidental LAN/public exposure of the Gateway port.
- Running as root in Docker (blast radius if exploited).
- Leaving additional services enabled (mDNS discovery, extra HTTP ports).
- “Snowflake” setups that depend on manually installing packages inside a running container. (i.e. fragile)

Risks this wrapper does **not** solve by itself:

- Prompt injection / social engineering via connected channels.
- Unsafe tool policies (e.g., letting untrusted users trigger shell tools).
- Giving the gateway Docker socket access for sandboxing without fully understanding the tradeoffs.

For those, follow Moltbot’s own security guidance... and common sense.

## References From Upstream Office Docs - NOT OURS

- Docker install guide: https://docs.molt.bot/install/docker
- Control UI and insecure HTTP explanation: https://docs.molt.bot/web/control-ui
- Security hardening guide (bind modes, mDNS, secrets, trusted proxies): https://docs.molt.bot/gateway/security
- CLI security audit: https://docs.molt.bot/cli (see `moltbot security audit`)

## Creator of Wrapper (I am _not_ the creator of Moltbot)

- Me: Anthony D. Maio
- Background:
  - Currently Engaged in Applied AI Engineering, LLMOps, AI Safety Tooling/Alignment/Benchmarks
  - 20 Years in Regulated Enterprise Software (Fintech/Platform/Trading/IAM)
  - Former DoD Signals Intelligence Contractor 2001-2002; Mobile Forensics Consultant
- Links:
  - LinkedIn: https://www.linkedin.com/in/anthony-maio
  - GitHub: https://www.github.com/anthony-maio
  - Portfolio: https://making-minds.ai

## Disclaimer, One Last Time

This is a best-effort hardening wrapper. It is not a guarantee of security.

Do not expose the Moltbot gateway to the public internet. If you need remote access, use a VPN/tailnet or HTTPS with a real firewall allowlist.
