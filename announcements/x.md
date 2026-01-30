# X posts

## Single post

OpenClaw's Control UI breaks WebCrypto over plain HTTP on LAN. Made a companion toolkit that spins up Caddy HTTPS in front of your gateway - auto-detects LAN IP, refuses public addresses, proper TLS.

github.com/anthony-maio/openclaw-hardening

## Thread

1/ OpenClaw v2026.1.29 hardened a lot of things (auth mandatory, fail-closed), but if you want to access the Control UI from another device on your LAN you hit a problem: WebCrypto only works in secure contexts.

2/ Plain HTTP on a LAN IP = WebCrypto fails = downgrade to token-only auth. The fix is HTTPS, even self-signed. Made a companion toolkit that runs Caddy in front of your gateway with auto-generated certs.

3/ Scripts auto-detect your LAN IP (IPv4 or IPv6), refuse to bind to public addresses, and give you proper TLS. Not a fork - just Caddy + shell scripts.

github.com/anthony-maio/openclaw-hardening
