#!/usr/bin/env bash
# Firewall rules. Run as root. Replace the placeholders first.
set -euo pipefail

DOCKER_BRIDGE_SUBNET="172.x.0.0/16"   # subnet of the npm_shared network
TAILSCALE_IP="100.x.y.z"              # this server's Tailscale address

ufw default deny incoming
ufw default allow outgoing

ufw allow 41641/udp                   # Tailscale tunnel setup
ufw allow in on tailscale0            # everything inside the tailnet, including SSH
ufw allow 80/tcp                      # reverse proxy
ufw allow 443/tcp                     # reverse proxy

# A native (non-Docker) service bound to the Tailscale IP and reached by the
# proxy container through the Docker bridge. "allow in on tailscale0" does not
# cover this path, so it needs its own rule:
# ufw allow from "$DOCKER_BRIDGE_SUBNET" to "$TAILSCALE_IP" port 8000 proto tcp

ufw --force enable
ufw status verbose
