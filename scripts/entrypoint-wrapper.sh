#!/bin/sh
# Entrypoint wrapper: prints a warning if publish address isn't loopback
# This runs inside the container at startup.

# Check if MOLTBOT_PUBLISH_ADDR was set to something non-loopback
# The host passes this via compose env, so we can read it here.
ADDR="${MOLTBOT_PUBLISH_ADDR:-127.0.0.1}"

warn_non_loopback() {
  echo ""
  echo "========================================================================"
  echo "  WARNING: Gateway is bound to ${ADDR} (not localhost)"
  echo "========================================================================"
  echo ""
  echo "  The gateway is accessible from the network. Make sure this is"
  echo "  intentional and that you have appropriate firewall rules in place."
  echo ""
  echo "  If you did not explicitly enable LAN access, check your .env file"
  echo "  and ensure MOLTBOT_PUBLISH_ADDR=127.0.0.1 for local-only access."
  echo ""
  echo "========================================================================"
  echo ""
}

# Warn on non-loopback addresses
case "$ADDR" in
  127.0.0.1|::1|localhost)
    # Safe, no warning needed
    ;;
  0.0.0.0|::)
    # Bound to all interfaces - definitely warn
    echo ""
    echo "========================================================================"
    echo "  DANGER: Gateway is bound to ALL INTERFACES (${ADDR})"
    echo "========================================================================"
    echo ""
    echo "  This exposes the gateway to your entire network (and potentially"
    echo "  the internet if you have no firewall). This is almost never what"
    echo "  you want."
    echo ""
    echo "  Unless you have a specific reason and proper firewall rules,"
    echo "  set MOLTBOT_PUBLISH_ADDR=127.0.0.1 in .env for local-only access."
    echo ""
    echo "========================================================================"
    echo ""
    ;;
  *)
    # Some specific IP - could be LAN, could be public
    warn_non_loopback
    ;;
esac

# Hand off to the original entrypoint / CMD
exec "$@"
