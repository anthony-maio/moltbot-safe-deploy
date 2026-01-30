#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

load_env

echo "Stopping Caddy HTTPS proxy..."
docker compose -f "$REPO_ROOT/compose.caddy.yml" down

echo "Done. Access OpenClaw directly at http://127.0.0.1:${OPENCLAW_GATEWAY_PORT:-18789}/"
