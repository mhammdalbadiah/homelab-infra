#!/usr/bin/env bash
# Start (or update) every service stack in this repo with podman-compose.
# Run on the Fedora host with sudo:
#   sudo /opt/homelab-infra/scripts/up-all.sh          # start everything
#   sudo /opt/homelab-infra/scripts/up-all.sh pull     # pull new images, then start
#   sudo /opt/homelab-infra/scripts/up-all.sh down     # stop everything
#
# A folder is skipped if it has no docker-compose.yaml, or if it has an example.env
# but no .env yet (so a stack never starts with placeholder passwords).

set -uo pipefail

ACTION="${1:-up}"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# start order: monitoring first, so it can watch the rest come up
SERVICES=(Node-Exporter Prometheus Grafana Uptime-Kuma Immich LocalStack Gitlab)

for svc in "${SERVICES[@]}"; do
    dir="${REPO_DIR}/${svc}"

    if [ ! -f "${dir}/docker-compose.yaml" ]; then
        echo "skip ${svc}: no docker-compose.yaml"
        continue
    fi

    if [ -f "${dir}/example.env" ] && [ ! -f "${dir}/.env" ]; then
        echo "skip ${svc}: copy example.env to .env and set the values first"
        continue
    fi

    echo "==> ${svc}"
    case "${ACTION}" in
        up)   (cd "${dir}" && podman-compose up -d) ;;
        pull) (cd "${dir}" && podman-compose pull && podman-compose up -d) ;;
        down) (cd "${dir}" && podman-compose down) ;;
        *)    echo "unknown action: ${ACTION} (use up, pull or down)"; exit 1 ;;
    esac
done

echo ""
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
