#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$REPO_ROOT/.env"
ENV_EXAMPLE="$REPO_ROOT/.env.example"

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "ERROR: Required command not found: $1" >&2
    exit 1
  }
}

is_linux() { [[ "${OSTYPE:-}" == linux* ]]; }
is_macos() { [[ "${OSTYPE:-}" == darwin* ]]; }

# IPv4 private range check (RFC 1918 + CGNAT/Tailscale + loopback + link-local)
is_private_ipv4() {
  local ip="$1"
  # 10.0.0.0/8
  [[ "$ip" =~ ^10\. ]] && return 0
  # 192.168.0.0/16
  [[ "$ip" =~ ^192\.168\. ]] && return 0
  # 172.16.0.0/12 (172.16.x.x - 172.31.x.x)
  [[ "$ip" =~ ^172\.(1[6-9]|2[0-9]|3[0-1])\. ]] && return 0
  # 127.0.0.0/8 (loopback)
  [[ "$ip" =~ ^127\. ]] && return 0
  # 169.254.0.0/16 (link-local)
  [[ "$ip" =~ ^169\.254\. ]] && return 0
  # 100.64.0.0/10 (CGNAT / Tailscale) - 100.64.x.x to 100.127.x.x
  [[ "$ip" =~ ^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\. ]] && return 0
  return 1
}

# IPv6 private range check: ULA (fc00::/7) or link-local (fe80::/10)
is_private_ipv6() {
  local ip="$1"
  # ULA: fc00::/7 - first hextet fc00-fdff (starts with fc or fd)
  [[ "$ip" =~ ^[fF][cCdD] ]] && return 0
  # Link-local: fe80::/10 - first hextet fe80-febf (fe8x, fe9x, feax, febx)
  [[ "$ip" =~ ^[fF][eE][89aAbB] ]] && return 0
  return 1
}

# Returns true if IP (v4 or v6) is private/local
is_private_ip() {
  local ip="$1"
  if [[ "$ip" =~ : ]]; then
    is_private_ipv6 "$ip"
  else
    is_private_ipv4 "$ip"
  fi
}

# Auto-detect LAN IP, preferring IPv4 but falling back to IPv6
# Returns empty string if nothing usable found
detect_lan_ip() {
  local ipv4="" ipv6=""

  # Try IPv4 first
  if is_linux; then
    ipv4="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if ($i=="src") {print $(i+1); exit}}')"
  elif is_macos; then
    ipv4="$(ipconfig getifaddr en0 2>/dev/null || true)"
  fi

  if [[ -n "$ipv4" ]] && is_private_ipv4 "$ipv4"; then
    echo "$ipv4"
    return 0
  fi

  # Fallback to IPv6
  if is_linux; then
    # Get ULA or link-local address (prefer ULA)
    ipv6="$(ip -6 addr show scope global 2>/dev/null | grep -oP '(?<=inet6 )[fd][0-9a-f:]+' | head -1)"
    if [[ -z "$ipv6" ]]; then
      ipv6="$(ip -6 addr show scope link 2>/dev/null | grep -oP '(?<=inet6 )fe80[0-9a-f:%]+' | head -1)"
    fi
  elif is_macos; then
    # macOS: try to get ULA first, then link-local
    ipv6="$(ifconfig en0 2>/dev/null | grep 'inet6 fd' | awk '{print $2}' | head -1)"
    if [[ -z "$ipv6" ]]; then
      ipv6="$(ifconfig en0 2>/dev/null | grep 'inet6 fe80' | awk '{print $2}' | head -1)"
    fi
  fi

  # Strip zone ID if present (e.g., fe80::1%en0 -> fe80::1)
  ipv6="${ipv6%%%*}"

  if [[ -n "$ipv6" ]] && is_private_ipv6 "$ipv6"; then
    echo "$ipv6"
    return 0
  fi

  # Return whatever IPv4 we found even if not private (caller will reject it)
  if [[ -n "$ipv4" ]]; then
    echo "$ipv4"
    return 0
  fi

  return 1
}

ensure_docker() {
  need_cmd docker
  docker info >/dev/null 2>&1 || {
    echo "ERROR: Docker daemon is not running or not accessible." >&2
    exit 1
  }
  docker compose version >/dev/null 2>&1 || {
    echo "ERROR: docker compose v2 is required (docker compose ...)." >&2
    exit 1
  }
}

load_env() {
  if [[ -f "$ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
  fi
}

write_env_kv() {
  local key="$1"; local value="$2"
  if [[ ! -f "$ENV_FILE" ]]; then
    cp "$ENV_EXAMPLE" "$ENV_FILE"
  fi
  if grep -qE "^${key}=" "$ENV_FILE"; then
    tmp="${ENV_FILE}.tmp"
    awk -v k="$key" -v v="$value" 'BEGIN{FS=OFS="="} $1==k{$0=k"="v} {print}' "$ENV_FILE" > "$tmp"
    mv "$tmp" "$ENV_FILE"
  else
    echo "${key}=${value}" >> "$ENV_FILE"
  fi
}

ensure_env_defaults() {
  [[ -f "$ENV_FILE" ]] || cp "$ENV_EXAMPLE" "$ENV_FILE"
  load_env

  if [[ -z "${OPENCLAW_GATEWAY_HOST:-}" ]]; then
    write_env_kv "OPENCLAW_GATEWAY_HOST" "127.0.0.1"
  fi
  if [[ -z "${OPENCLAW_GATEWAY_PORT:-}" ]]; then
    write_env_kv "OPENCLAW_GATEWAY_PORT" "18789"
  fi
  if [[ -z "${OPENCLAW_PUBLISH_ADDR:-}" ]]; then
    write_env_kv "OPENCLAW_PUBLISH_ADDR" "127.0.0.1"
  fi
  if [[ -z "${OPENCLAW_HTTPS_PORT:-}" ]]; then
    write_env_kv "OPENCLAW_HTTPS_PORT" "8443"
  fi

  load_env
}
