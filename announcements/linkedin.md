# LinkedIn post

OpenClaw v2026.1.29 shipped with some solid security improvements - auth is now mandatory, fail-closed by default, mDNS disclosure minimized. But there's still a gap when you want to access the Control UI from another device on your LAN.

The UI uses WebCrypto for device identity, which only works in "secure contexts" - HTTPS or localhost. If you hit it over plain HTTP on a LAN IP, WebCrypto fails and you're stuck with token-only auth.

Put together a small companion toolkit that spins up a Caddy HTTPS reverse proxy in front of your OpenClaw gateway. Auto-detects your LAN IP, refuses to bind to public addresses, and gives you proper TLS so WebCrypto works.

Also includes IPv6 support since macOS often prefers v6 addresses these days.

github.com/anthony-maio/openclaw-hardening

Not a fork, doesn't touch OpenClaw's code - just a Caddy container and some shell scripts that enforce private IP binding.
