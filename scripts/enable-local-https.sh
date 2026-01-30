#!/usr/bin/env bash
set -euo pipefail

# Enable HTTPS on localhost only (no LAN exposure).
# Useful when you need WebCrypto/secure context but don't want network access.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_env_defaults

# Force loopback binding
write_env_kv "MOLTBOT_PUBLISH_ADDR" "127.0.0.1"
load_env

echo "Starting HTTPS reverse-proxy (Caddy) on localhost only: https://127.0.0.1:${MOLTBOT_HTTPS_PORT}/"
echo
echo "This gives you a secure context (WebCrypto works) without LAN exposure."
echo "You will get a certificate warning unless you trust the local CA."

docker compose -f "$REPO_ROOT/compose.yml" -f "$REPO_ROOT/compose.https.yml" up -d --force-recreate
