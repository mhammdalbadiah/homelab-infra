# Uptime Kuma on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![Shell](https://img.shields.io/badge/Shell-Nushell-3AA675)
![Uptime Kuma](https://img.shields.io/badge/Uptime%20Kuma-v2-5CDD8B?logo=uptimekuma&logoColor=white)

Self-hosted uptime monitoring for my homelab servers and services. It checks everything every minute and tells me when something goes down.

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Runtime | Podman (rootful) + podman-compose |
| Image | `docker.io/louislam/uptime-kuma:2` |
| Port | `3001` |
| Database | SQLite |
| Data | named volume `uptime-kuma_uptime-kuma-data` |

> On Proxmox this ran in an unprivileged Fedora LXC, where rootless Podman broke (`newuidmap: write to uid_map failed`). On bare metal that problem is gone. It still runs rootful with `sudo`, like every other service here, so all containers are managed the same way.

---

## Files

```
Uptime-Kuma/
├── README.md               # this file
├── docker-compose.yaml     # the default way to run it
└── uptime-kuma.container   # optional Quadlet (systemd) version, same container
```

---

## Setup

Do the [host setup](../host/) first.

### 1. Start it

```sh
cd /opt/homelab-infra/Uptime-Kuma
sudo podman-compose up -d
sudo podman-compose ps
```

### 2. Open the port

```sh
sudo firewall-cmd --permanent --add-port=3001/tcp
sudo firewall-cmd --reload
```

### 3. First login

Open `http://192.168.8.7:3001`, then:

1. Pick **SQLite** for the database (lightest option, perfect for a homelab)
2. Create the admin account
3. Enable 2FA: Settings → Security

### 4. Monitors to add

| Monitor | Type | Target |
|---|---|---|
| Fedora host (Cockpit) | HTTP(s) | `https://192.168.8.7:9090` (ignore TLS errors) |
| Immich | HTTP | `http://192.168.8.7:2283` |
| Prometheus | HTTP | `http://192.168.8.7:9091/-/healthy` |
| Grafana | HTTP | `http://192.168.8.7:3000/api/health` |
| LocalStack | HTTP | `http://192.168.8.7:4566/_localstack/health` |
| GitLab | HTTP | `http://192.168.8.7:8929/-/health` |
| Raspberry Pi | Ping | the Pi's LAN IP |

---

## Optional: run it as a Quadlet instead

Quadlet is how RHEL wants containers managed: systemd owns the container directly. Use it **instead of** compose, not together.

```sh
cd /opt/homelab-infra/Uptime-Kuma
sudo podman-compose down
sudo cp uptime-kuma.container /etc/containers/systemd/
sudo systemctl daemon-reload
sudo systemctl start uptime-kuma
sudo systemctl status uptime-kuma --no-pager
```

| Key | What it does |
|---|---|
| `Image` | Fully qualified image name (required for auto-updates) |
| `ContainerName` | Fixed name instead of a random one |
| `PublishPort` | Exposes the web UI on port 3001 |
| `Volume` | Named volume that stores the database and settings |
| `AutoUpdate=registry` | Allows `podman-auto-update` to pull new images |
| `Restart=always` | systemd restarts the container if it crashes |
| `WantedBy=multi-user.target` | Starts the service at boot |

Turn on automatic updates (Quadlet version only):

```sh
sudo systemctl enable --now podman-auto-update.timer
```

> The Quadlet makes a volume named `uptime-kuma-data`, while compose names it `uptime-kuma_uptime-kuma-data`. Switching between them starts with an empty database unless you copy the data over (see Backup).

---

## Updating

```sh
cd /opt/homelab-infra/Uptime-Kuma
sudo podman-compose pull
sudo podman-compose up -d
sudo podman image prune -f
```

---

## Backup

```sh
sudo mkdir -p /mnt/hdd1/backups
cd /opt/homelab-infra/Uptime-Kuma
sudo podman-compose stop
sudo podman volume export uptime-kuma_uptime-kuma-data --output /mnt/hdd1/backups/uptime-kuma.tar
sudo podman-compose start
```

Restore into an empty volume:

```sh
sudo podman volume import uptime-kuma_uptime-kuma-data /mnt/hdd1/backups/uptime-kuma.tar
```

> Keep the data on local storage. Uptime Kuma does not support NFS for its data directory.

---

## Useful commands

```sh
# status
sudo podman-compose ps

# live logs
sudo podman logs -f uptime-kuma

# restart
sudo podman-compose restart

# real memory usage
sudo podman stats --no-stream uptime-kuma
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Can't open `:3001` from another device | `sudo firewall-cmd --permanent --add-port=3001/tcp` then `--reload` |
| Port 3001 already in use | The Quadlet and compose versions are both running. Stop one |
| `Unit uptime-kuma.service not found` (Quadlet) | Typo in the file. Run `/usr/libexec/podman/quadlet -dryrun`, fix it, then `sudo systemctl daemon-reload` |
| Container gone after reboot | `sudo systemctl enable --now podman-restart.service` |
| `The mkdir command doesn't have flag -p` | Nushell's `mkdir` creates parents by itself. Use `mkdir dir` or `^mkdir -p dir` |
| `log file:` prompt in the status output | You pressed `s` inside the pager. Press `Esc` then `q`, or use `--no-pager` |

## Nushell vs Bash cheat sheet

| Bash | Nushell |
|---|---|
| `mkdir -p dir` | `mkdir dir` or `^mkdir -p dir` |
| `$USER` | `$env.USER` |
| `cmd1 && cmd2` | `cmd1; cmd2` |
| `cat file` | `open --raw file` |
| `$(id -u)` inside a path | `$"/run/user/(id -u \| str trim)"` |

---

## References

- [Uptime Kuma](https://github.com/louislam/uptime-kuma)
- [podman-compose](https://github.com/containers/podman-compose)
- [Podman Quadlet documentation](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)
