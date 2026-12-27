# Node Exporter on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![Prometheus](https://img.shields.io/badge/Prometheus-node__exporter-E6522C?logo=prometheus&logoColor=white)

Exposes the Fedora host's hardware and OS stats (CPU, RAM, disks, network, temps) so [Prometheus](../Prometheus/) can scrape them.

On Proxmox this was the `prometheus-node-exporter` apt package on the host. Now it's a container, but it uses the **host network and host PID namespace**, so it still reports the real machine.

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Image | `quay.io/prometheus/node-exporter:latest` |
| Port | `9100` (on the host network) |
| Metrics URL | `http://192.168.8.7:9100/metrics` |
| Data | none (stateless) |

---

## Files

```
Node-Exporter/
├── README.md             # this file
└── docker-compose.yaml   # node-exporter with host network, host PID, read-only /
```

---

## Setup

Do the [host setup](../host/) first.

### 1. Start it

```sh
cd /opt/homelab-infra/Node-Exporter
sudo podman-compose up -d
sudo podman-compose ps
```

### 2. Check it

```sh
curl -s http://localhost:9100/metrics | head
```

### 3. Open the port (only if something off the box scrapes it)

Prometheus on the same host uses `localhost`, so this is optional:

```sh
sudo firewall-cmd --permanent --add-port=9100/tcp
sudo firewall-cmd --reload
```

---

## Why the compose file looks like that

| Setting | Why |
|---|---|
| `network_mode: host` | Reports the host's real network interfaces, listens on host port 9100 |
| `pid: host` | Sees the host's processes |
| `/:/host:ro,rslave` + `--path.rootfs=/host` | Reads the host filesystem (read-only) for disk stats |
| `security_opt: label=disable` | SELinux would block reading the whole host. Relabeling `/` with `:Z` would break the host, so SELinux is off for this one container only |

---

## Updating

```sh
cd /opt/homelab-infra/Node-Exporter
sudo podman-compose pull
sudo podman-compose up -d
```

---

## Backup

Nothing to back up. It keeps no data.

---

## Useful commands

```sh
# status
sudo podman-compose ps

# logs
sudo podman logs -f node-exporter

# a few useful metrics
curl -s http://localhost:9100/metrics | grep -E '^node_(load1|memory_MemAvailable_bytes|filesystem_avail_bytes)'
```

---

## References

- [Node Exporter](https://github.com/prometheus/node_exporter)
- [Monitoring Linux host metrics with Node Exporter](https://prometheus.io/docs/guides/node-exporter/)
