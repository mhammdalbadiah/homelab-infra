# Grafana on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![Grafana](https://img.shields.io/badge/Grafana-dashboards-F46800?logo=grafana&logoColor=white)

Dashboards for the homelab. Grafana reads the metrics that [Prometheus](../Prometheus/) collects from [Node Exporter](../Node-Exporter/).

Before, Prometheus and Grafana shared one compose file in a Debian LXC. Now each one has its own folder, and the Prometheus data source is added automatically.

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Image | `docker.io/grafana/grafana:latest` |
| Port | `3000` |
| Web UI | `http://192.168.8.7:3000` |
| Network | host network (reaches Prometheus on `localhost:9091`) |
| Data | named volume `grafana_grafana-data` |
| Login | from `.env` (`GF_SECURITY_ADMIN_USER` / `GF_SECURITY_ADMIN_PASSWORD`) |

---

## Files

```
Grafana/
├── README.md                          # this file
├── docker-compose.yaml                # Grafana on port 3000, host network
├── example.env                        # admin login (copy to .env)
├── .gitignore                         # keeps the real .env out of git
└── provisioning/
    └── datasources/
        └── prometheus.yml             # Prometheus data source at localhost:9091
```

---

## Setup

Do the [host setup](../host/) first, then start [Node-Exporter/](../Node-Exporter/) and [Prometheus/](../Prometheus/).

### 1. Create the `.env`

```sh
cd /opt/homelab-infra/Grafana
cp example.env .env
vim .env
```

Set `GF_SECURITY_ADMIN_PASSWORD` to a real password.

> Grafana only reads the admin password on the **first** start. To change it later, use the web UI (Profile → Change password).

### 2. Start it

```sh
sudo podman-compose up -d
sudo podman-compose ps
```

### 3. Open the port

```sh
sudo firewall-cmd --permanent --add-port=3000/tcp
sudo firewall-cmd --reload
```

### 4. Log in and add a dashboard

1. Open `http://192.168.8.7:3000` and log in with the `.env` user
2. **Connections → Data sources**: `Prometheus` is already there. Click **Test**
3. **Dashboards → New → Import**, enter ID `1860` (Node Exporter Full), pick the Prometheus data source, **Import**

---

## Updating

```sh
cd /opt/homelab-infra/Grafana
sudo podman-compose pull
sudo podman-compose up -d
sudo podman image prune -f
```

---

## Backup

Dashboards, users and settings live in the named volume:

```sh
sudo mkdir -p /mnt/hdd1/backups
cd /opt/homelab-infra/Grafana
sudo podman-compose stop
sudo podman volume export grafana_grafana-data --output /mnt/hdd1/backups/grafana.tar
sudo podman-compose start
```

> Also keep a copy of `.env`.

---

## Useful commands

```sh
# status
sudo podman-compose ps

# logs
sudo podman logs -f grafana

# health check
curl -s http://localhost:3000/api/health

# reset the admin password
sudo podman exec -it grafana grafana cli admin reset-admin-password <new-password>
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Data source test fails | Prometheus isn't running on `9091`: `cd ../Prometheus` then `sudo podman-compose up -d` |
| `env file .env not found` | Copy `example.env` to `.env` first |
| Login fails with the `.env` password | The password only applies on the first start. Reset it with the command above |
| Can't open `:3000` from another device | `sudo firewall-cmd --permanent --add-port=3000/tcp` then `--reload` |

---

## References

- [Grafana documentation](https://grafana.com/docs/grafana/latest/)
- [Grafana provisioning](https://grafana.com/docs/grafana/latest/administration/provisioning/)
- [Node Exporter Full dashboard](https://grafana.com/grafana/dashboards/1860-node-exporter-full/)
