# Design Notes (why this wrapper exists)

## Key goal

Make the safest deployment the easiest deployment.

The audience is non-technical users who will copy/paste the shortest guide they find. The wrapper therefore optimizes for:
- minimal steps
- defaults that fail-closed (local-only)
- explicit opt-ins for riskier modes

## Why base on the official image

Moltbot publishes an official container image (`ghcr.io/moltbot/moltbot`). Using it:
- reduces accusations of “Trojan fork”
- keeps upstream updates straightforward
- avoids embedding git clone/build logic in user installs

## Why host-side binding is the guardrail

In Docker, the service must usually listen on a routable interface inside the container, otherwise port publishing can fail.

Therefore, we keep the process reachable inside the container and restrict exposure by binding the host-side published port to loopback by default.

## Why we disable Bonjour/mDNS

Upstream notes that mDNS discovery can leak operational details on the local network. Disabling it is a safe default for anything that might be exposed beyond a single trusted machine.

## Why we disable Canvas host

The canvas host is an additional HTTP server. If you don't need it, it is a pure attack-surface increase.

## Why we bake apt packages at build time

Installing system packages inside a running container:
- is not persistent
- makes restarts fragile
- encourages users to `docker exec` as root

Instead, we install common dependencies once at build time.
