# Grafana + Prometheus on LXC (Docker Compose)

![Debian](https://img.shields.io/badge/Debian-LXC-A81D33?logo=debian&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Proxmox](https://img.shields.io/badge/Proxmox-LXC-E57000?logo=proxmox&logoColor=white)
![Prometheus](https://img.shields.io/badge/Prometheus-metrics-E6522C?logo=prometheus&logoColor=white)
![Grafana](https://img.shields.io/badge/Grafana-dashboards-F46800?logo=grafana&logoColor=white)

Monitoring stack for the homelab: Prometheus collects the metrics, Grafana turns them into dashboards. Both run as Docker containers inside one LXC, and Node Exporter on the Proxmox host exposes the host's stats.

| Component | Choice |
|---|---|
| Host | Proxmox VE |
| Container | LXC (Debian) |
| Runtime | Docker + Docker Compose plugin |
| Stack folder | `/opt/monitoring` |
| Prometheus port | `9090` |
| Grafana port | `3000` |
| Host metrics | `prometheus-node-exporter` on the Proxmox host |

---

## Files

```
Grafana/
├── README.md            # this file, setup walkthrough
├── docker-compose.yml   # Prometheus + Grafana stack
└── prometheus.yml       # Prometheus scrape config
```

---

## Setup

### 1. Create the container

Make a new CT in Proxmox, then start it.

### 2. Update it

```sh
apt update && apt upgrade -y
# no "sudo" because I'm already root
```

### 3. Install the prerequisites

```sh
apt install -y curl apt-transport-https ca-certificates gnupg lsb-release
```

### 4. Add Docker's GPG key

```sh
mkdir -p /etc/apt/keyrings && curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
```

### 5. Add Docker's repo

```sh
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
  $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
```

### 6. Install Docker Engine and the Compose plugin

```sh
apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
```

### 7. Verify Docker

```sh
docker compose version
```

### 8. Create the config folder

```sh
mkdir -p /opt/monitoring && cd /opt/monitoring
```

### 9. Add the 2 files

Copy [`docker-compose.yml`](docker-compose.yml) and [`prometheus.yml`](prometheus.yml) from this folder into `/opt/monitoring`.

| File | What it does |
|---|---|
| `docker-compose.yml` | Runs `prom/prometheus` on `9090` and `grafana/grafana` on `3000`, with named volumes for their data |
| `prometheus.yml` | Scrapes every `15s`; the `prometheus` job scrapes `localhost:9090` |

### 10. Launch the stack

```sh
docker compose up -d
```

### 11. Install Node Exporter on the Proxmox host

Run this on the **Proxmox host**, not inside the container:

```sh
apt update && apt install -y prometheus-node-exporter
```

---

## Open the web UIs

| UI | Address |
|---|---|
| Prometheus | `http://<container-ip>:9090` |
| Grafana | `http://<container-ip>:3000` |

> Grafana's login comes from `docker-compose.yml` (`GF_SECURITY_ADMIN_USER` / `GF_SECURITY_ADMIN_PASSWORD`). Change the password after the first login.

---

## Useful commands

```sh
# status of the stack
docker compose ps

# live logs
docker compose logs -f

# restart everything
docker compose restart

# pull newer images and recreate
docker compose pull && docker compose up -d
```

---

## References

- [Prometheus documentation](https://prometheus.io/docs/)
- [Grafana documentation](https://grafana.com/docs/grafana/latest/)
- [Docker Engine on Debian](https://docs.docker.com/engine/install/debian/)
- [Proxmox LXC documentation](https://pve.proxmox.com/wiki/Linux_Container)
