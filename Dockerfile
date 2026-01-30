# Moltbot Safe Deploy
#
# This image is intentionally a *thin* wrapper on the official Moltbot container image.
# Goals:
#   - Keep upstream as the source of truth for the gateway binary + UI.
#   - Bake common skill OS dependencies at build time (no post-start installs).
#   - Preserve upstream runtime hardening (non-root uid 1000).
# See repo for more information https://www.github.com/anthony-maio/moltbot-safe-deploy

ARG BASE_IMAGE=ghcr.io/moltbot/moltbot:main
FROM ${BASE_IMAGE}

# Optional extra packages installed at build time.
# IMPORTANT: This affects *build reliability* only. The runtime does not re-install packages.
ARG APT_PACKAGES="ffmpeg python3 python3-venv git curl ca-certificates"

USER root
RUN if [ -n "${APT_PACKAGES}" ]; then \
      apt-get update && \
      DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ${APT_PACKAGES} && \
      apt-get clean && \
      rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*; \
    fi

# Copy entrypoint wrapper (prints warning if bound to non-loopback)
COPY scripts/entrypoint-wrapper.sh /usr/local/bin/entrypoint-wrapper.sh
RUN chmod +x /usr/local/bin/entrypoint-wrapper.sh

# Drop back to upstream's non-root user.
USER node

# Wrap upstream entrypoint with our warning script
ENTRYPOINT ["/usr/local/bin/entrypoint-wrapper.sh", "node", "dist/index.js"]
CMD ["gateway"]
