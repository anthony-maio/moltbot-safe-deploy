#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_env_defaults

load_env
if [[ "${OPENCLAW_PUBLISH_ADDR:-127.0.0.1}" == "127.0.0.1" ]]; then
  IP="$(detect_lan_ip || true)"

  if [[ -z "$IP" ]]; then
    echo "ERROR: Could not auto-detect a LAN IP (tried IPv4 and IPv6)."
    echo "Set OPENCLAW_PUBLISH_ADDR in .env and rerun."
    exit 1
  fi

  if ! is_private_ip "$IP"; then
    echo "REFUSING: Detected IP does not look like a private LAN IP: $IP"
    echo "If this is a VPS, prefer a VPN/tailnet. If you truly need public exposure, do it intentionally with a firewall."
    exit 1
  fi

  # Note if we're using IPv6
  if [[ "$IP" =~ : ]]; then
    echo "Note: Using IPv6 address. Make sure your LAN clients support IPv6."
  fi

  write_env_kv "OPENCLAW_PUBLISH_ADDR" "$IP"
fi
load_env

echo "Starting HTTPS reverse-proxy (Caddy) on: https://${OPENCLAW_PUBLISH_ADDR}:${OPENCLAW_HTTPS_PORT}/"
echo
echo "You will get a certificate warning unless you trust the local CA."
echo "Proceeding anyway still yields an HTTPS origin (WebCrypto works; no insecure-auth downgrade needed)."
echo
echo "Proxying to OpenClaw gateway at: ${OPENCLAW_GATEWAY_HOST}:${OPENCLAW_GATEWAY_PORT}"

docker compose -f "$REPO_ROOT/compose.caddy.yml" up -d --force-recreate
