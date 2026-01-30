#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_env_defaults

CONF="$(config_path)"
if [[ ! -f "$CONF" ]]; then
  echo "ERROR: Config not found: $CONF"
  echo "Run ./scripts/install.sh first (it runs onboarding)."
  exit 1
fi

echo "ENABLING INSECURE HTTP CONTROL UI (token-only)..."
echo "This disables device identity + pairing for the Control UI. Use only if you trust the network."
echo

docker compose -f "$REPO_ROOT/compose.yml" run --rm \
  --entrypoint "node /opt/moltbot-safe-tools/configure.js set gateway.controlUi.allowInsecureAuth true" \
  moltbot

echo
echo "Restarting gateway..."
docker compose -f "$REPO_ROOT/compose.yml" up -d --force-recreate moltbot
