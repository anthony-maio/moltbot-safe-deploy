#!/usr/bin/env bash
set -euo pipefail

# OpenClaw Hardening Companion - Quick Install
#
# This sets up the Caddy HTTPS proxy for your OpenClaw installation.
# Prerequisites: OpenClaw installed and running, Docker available.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "OpenClaw Hardening Companion - Setup"
echo "====================================="
echo

# Check Docker
if ! command -v docker &>/dev/null; then
  echo "ERROR: Docker is required but not found."
  echo "Install Docker Desktop or Docker Engine first."
  exit 1
fi

if ! docker info &>/dev/null 2>&1; then
  echo "ERROR: Docker daemon is not running."
  echo "Start Docker Desktop or the Docker service."
  exit 1
fi

# Create .env if needed
if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "Created .env from template."
fi

# Source common functions
source scripts/_common.sh

# Detect LAN IP
echo "Detecting LAN IP..."
IP="$(detect_lan_ip || true)"

if [[ -z "$IP" ]]; then
  echo "Could not auto-detect LAN IP. Using localhost only."
  IP="127.0.0.1"
elif ! is_private_ip "$IP"; then
  echo "Detected IP ($IP) is not a private address. Using localhost only."
  IP="127.0.0.1"
else
  echo "Detected LAN IP: $IP"
fi

write_env_kv "OPENCLAW_PUBLISH_ADDR" "$IP"

# Check if OpenClaw is running
echo
echo "Checking for OpenClaw gateway..."
if curl -s --connect-timeout 2 "http://127.0.0.1:18789/" &>/dev/null; then
  echo "Found OpenClaw gateway at 127.0.0.1:18789"
  write_env_kv "OPENCLAW_GATEWAY_HOST" "host.docker.internal"
elif docker ps --format '{{.Names}}' | grep -q openclaw; then
  echo "Found OpenClaw Docker container"
  write_env_kv "OPENCLAW_GATEWAY_HOST" "openclaw-gateway"
else
  echo "WARNING: Could not detect running OpenClaw gateway."
  echo "Make sure OpenClaw is running before using the HTTPS proxy."
  write_env_kv "OPENCLAW_GATEWAY_HOST" "host.docker.internal"
fi

load_env

echo
echo "Setup complete!"
echo
echo "To start the HTTPS proxy:"
echo "  ./scripts/enable-https.sh"
echo
echo "Then access OpenClaw at:"
if [[ "$IP" == "127.0.0.1" ]]; then
  echo "  https://127.0.0.1:${OPENCLAW_HTTPS_PORT:-8443}/"
else
  echo "  https://${IP}:${OPENCLAW_HTTPS_PORT:-8443}/"
fi
echo
echo "You'll get a certificate warning (expected). After proceeding, WebCrypto works."
