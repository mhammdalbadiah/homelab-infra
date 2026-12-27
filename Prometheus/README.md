# Prometheus on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![Prometheus](https://img.shields.io/badge/Prometheus-metrics-E6522C?logo=prometheus&logoColor=white)

Metrics collection for the homelab. Prometheus scrapes [Node Exporter](../Node-Exporter/) every 15 seconds and keeps 30 days of history. [Grafana](../Grafana/) reads from it for dashboards.

On Proxmox this ran in Docker inside a RHEL 10 VM (`192.168.8.248`). Now it's a container on the Fedora host itself.

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Image | `docker.io/prom/prometheus:latest` |
| Port | **`9091`** (Cockpit already uses `9090` on this host) |
| Web UI | `http://192.168.8.7:9091` |
| Network | host network (reaches Node Exporter on `localhost:9100`) |
| Data | named volume `prometheus_prometheus-data` |
| Retention | 30 days |

---

## Files

```
Prometheus/
├── README.md             # this file
├── docker-compose.yaml   # Prometheus on port 9091, host network
└── prometheus.yml        # scrape config (Prometheus itself + the Fedora host)
```

---

## Setup

Do the [host setup](../host/) first, and start [Node-Exporter/](../Node-Exporter/) so there's something to scrape.

### 1. Start it

```sh
cd /opt/homelab-infra/Prometheus
sudo podman-compose up -d
sudo podman-compose ps
```

### 2. Open the port

```sh
sudo firewall-cmd --permanent --add-port=9091/tcp
sudo firewall-cmd --reload
```

### 3. Check the targets

Open `http://192.168.8.7:9091/targets`. Both `prometheus` and `fedora-host` should be **UP**.

Or from the shell:

```sh
curl -s http://localhost:9091/api/v1/targets | python3 -m json.tool | grep -E '"job"|"health"'
```

---

## Scrape config

| Job | Target | What |
|---|---|---|
| `prometheus` | `localhost:9091` | Prometheus's own metrics |
| `fedora-host` | `localhost:9100` | The Fedora host, from Node Exporter |
| `raspberry-pi` | `<pi-lan-ip>:9100` | Commented out until node_exporter runs on the Pi |

After editing `prometheus.yml`, reload without a restart:

```sh
curl -X POST http://localhost:9091/-/reload
```

---

## Updating

```sh
cd /opt/homelab-infra/Prometheus
sudo podman-compose pull
sudo podman-compose up -d
sudo podman image prune -f
```

---

## Backup

The config is in git. The metrics are in the named volume:

```sh
sudo mkdir -p /mnt/hdd1/backups
cd /opt/homelab-infra/Prometheus
sudo podman-compose stop
sudo podman volume export prometheus_prometheus-data --output /mnt/hdd1/backups/prometheus.tar
sudo podman-compose start
```

> For a homelab it's fine to lose old metrics. The config is what matters, and that's in this repo.

---

## Useful commands

```sh
# status
sudo podman-compose ps

# logs
sudo podman logs -f prometheus

# health check
curl -s http://localhost:9091/-/healthy

# check the config before reloading
sudo podman exec prometheus promtool check config /etc/prometheus/prometheus.yml
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `bind: address already in use` on 9090 | That's Cockpit. This compose file uses `9091`, keep it |
| `fedora-host` target is DOWN | Node Exporter isn't running: `cd ../Node-Exporter` then `sudo podman-compose up -d` |
| `permission denied` reading `prometheus.yml` | SELinux label. Keep the `:Z` on that bind mount |
| Can't open `:9091` from another device | `sudo firewall-cmd --permanent --add-port=9091/tcp` then `--reload` |

---

## References

- [Prometheus documentation](https://prometheus.io/docs/)
- [Prometheus configuration](https://prometheus.io/docs/prometheus/latest/configuration/configuration/)
- [podman-compose](https://github.com/containers/podman-compose)
