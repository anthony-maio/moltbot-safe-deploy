#!/usr/bin/env bash
set -euo pipefail

BUILD_LOCAL=0
for arg in "$@"; do
  case "$arg" in
    --build) BUILD_LOCAL=1 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/_common.sh"

ensure_docker
ensure_data_dirs
ensure_env_defaults

if [[ $BUILD_LOCAL -eq 1 ]]; then
  echo "[1/4] Building local image..."
  docker compose -f "$REPO_ROOT/compose.yml" build --pull
else
  echo "[1/4] Pulling pre-built image from Docker Hub..."
  docker compose -f "$REPO_ROOT/compose.yml" pull moltbot
fi

CONF="$(config_path)"
if [[ ! -f "$CONF" ]]; then
  echo "[2/4] First run: launching Moltbot onboarding wizard..."
  echo "  - This writes config under: $CONF"
  docker compose -f "$REPO_ROOT/compose.yml" run --rm \
    --entrypoint "node dist/index.js onboard" moltbot
else
  echo "[2/4] Config already present: $CONF"
fi

echo "[3/4] Starting Moltbot gateway..."
docker compose -f "$REPO_ROOT/compose.yml" up -d moltbot

load_env
LAN_IP=""
if is_linux; then
  LAN_IP="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if ($i=="src") {print $(i+1); exit}}')"
elif is_macos; then
  LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || true)"
fi

echo "[4/4] Done."
echo
echo "Local Control UI: http://127.0.0.1:${MOLTBOT_HTTP_PORT}/"
if [[ -n "$LAN_IP" ]]; then
  echo "(Host LAN IP appears to be: $LAN_IP)"
fi

echo
echo "Gateway token (required):"
echo "  ${CLAWDBOT_GATEWAY_TOKEN}"
echo
echo "Useful commands:"
echo "  View logs:   docker compose logs -f moltbot"
echo "  Stop:        docker compose down"
echo "  Security:    ./scripts/security-audit.sh"
echo "  LAN access:  ./scripts/enable-lan.sh   (opt-in)"
echo "  HTTPS:       ./scripts/enable-https.sh (recommended if you need remote UI)"
