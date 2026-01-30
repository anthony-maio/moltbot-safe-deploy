#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"
ensure_docker
ensure_env_defaults
docker compose -f "$REPO_ROOT/compose.yml" up -d moltbot
