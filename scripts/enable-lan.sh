#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_env_defaults

IP="$(detect_lan_ip || true)"

if [[ -z "$IP" ]]; then
  echo "ERROR: Could not auto-detect a LAN IP (tried IPv4 and IPv6)."
  echo "Set MOLTBOT_PUBLISH_ADDR manually in .env (private LAN IP) and rerun."
  exit 1
fi

if ! is_private_ip "$IP"; then
  echo "REFUSING: Detected IP does not look like a private LAN IP: $IP"
  echo
  echo "Binding the gateway port to a public interface is how people end up on Shodan."
  echo "If this is a VPS and you really need remote access, use HTTPS (./scripts/enable-https.sh)"
  echo "or a VPN/tailnet (preferred)."
  exit 1
fi

# Note if we're using IPv6
if [[ "$IP" =~ : ]]; then
  echo "Note: Using IPv6 address. Make sure your LAN clients support IPv6."
fi

write_env_kv "MOLTBOT_PUBLISH_ADDR" "$IP"
load_env

echo "Enabling LAN access on: http://${MOLTBOT_PUBLISH_ADDR}:${MOLTBOT_HTTP_PORT}/"
echo
echo "IMPORTANT: Opening the Control UI over plain HTTP on LAN can require an auth downgrade"
echo "(browser blocks WebCrypto/device identity). Recommended: use HTTPS via ./scripts/enable-https.sh"
echo "If you insist on HTTP anyway: run ./scripts/enable-insecure-http-ui.sh (token-only, weaker)."

docker compose -f "$REPO_ROOT/compose.yml" up -d --force-recreate moltbot
