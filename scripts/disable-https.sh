#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_env_defaults

echo "Stopping HTTPS reverse-proxy (Caddy)..."
docker compose -f "$REPO_ROOT/compose.yml" -f "$REPO_ROOT/compose.https.yml" down

echo "Starting gateway (HTTP) with host-side bind: ${MOLTBOT_PUBLISH_ADDR:-127.0.0.1}:${MOLTBOT_HTTP_PORT:-18789}"
docker compose -f "$REPO_ROOT/compose.yml" up -d --force-recreate moltbot
