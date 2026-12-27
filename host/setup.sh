#!/usr/bin/env bash
# Fedora Server 45 base setup for the homelab (steps 2, 4, 5 and 6 of host/README.md).
# Run as the admin user (with sudo rights), not as root:
#   bash host/setup.sh
# Mounting the data drives (step 3) is manual on purpose, because it needs your UUIDs.

set -euo pipefail

REPO_URL="https://github.com/mhammdalbadiah/homelab-infra.git"
REPO_DIR="/opt/homelab-infra"

# ports: Immich, Uptime Kuma, Prometheus, Node Exporter, Grafana, LocalStack, GitLab web, GitLab SSH
PORTS=(2283 3001 9091 9100 3000 4566 8929 2424)

echo "[1/5] Updating the system..."
sudo dnf upgrade --refresh -y

echo "[2/5] Installing Podman, podman-compose and Cockpit..."
sudo dnf install -y podman podman-compose cockpit cockpit-podman cockpit-storaged \
    vim git btop policycoreutils-python-utils
sudo systemctl enable --now cockpit.socket

echo "[3/5] Enabling container autostart and the Podman API socket..."
sudo systemctl enable --now podman-restart.service
sudo systemctl enable --now podman.socket

echo "[4/5] Opening firewall ports..."
for port in "${PORTS[@]}"; do
    sudo firewall-cmd --permanent --add-port="${port}/tcp"
done
sudo firewall-cmd --reload

echo "[5/5] Cloning the repo to ${REPO_DIR}..."
if [ -d "${REPO_DIR}/.git" ]; then
    echo "Repo already there, pulling instead."
    git -C "${REPO_DIR}" pull --ff-only
else
    sudo git clone "${REPO_URL}" "${REPO_DIR}"
    sudo chown -R "$(id -un):$(id -gn)" "${REPO_DIR}"
fi

echo ""
echo "Done."
echo "Next: mount the data drives (host/README.md step 3), then set up Tailscale (Tailscale/README.md)."
echo "Then start the services: sudo ${REPO_DIR}/scripts/up-all.sh"
