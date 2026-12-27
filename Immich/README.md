# Immich on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![Immich](https://img.shields.io/badge/Immich-v3.4.3-4250AF?logo=immich&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-subnet_router-242424?logo=tailscale&logoColor=white)

My self-hosted photo and video library. Basically my own Google Photos: the phone app backs up the camera roll automatically, and everything stays on my own hardware.

![Immich web UI](images/immich-web.png)

> The map in the screenshot is blurred on purpose, because it shows where my photos were taken.

---

## Why Immich (and why I removed Nextcloud)

I used to run [Nextcloud](../archive/Nextcloud/) for my files and photo backup. It worked, but it was **too heavy** for what I actually used it for, and it runs on **PHP** (Apache + PHP + MariaDB), which I didn't want to keep maintaining just for photos.

Immich is built only for photos and videos, so it does that one job really well:

- Automatic backup from the phone app (iOS and Android)
- Fast timeline, albums, sharing and favorites
- Face recognition, smart search ("beach", "car", ...) and a map of where photos were taken
- Runs as a few containers, so installing and updating is one compose command

---

## Specs

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Runtime | Podman (rootful) + podman-compose |
| Web port | `2283` |
| Photos | `/mnt/hdd1/immich` on the 465 GB HDD |
| Database | `/srv/immich/postgres` on the internal SSD |
| ML model cache | named volume `immich_model-cache` |
| Remote access | Tailscale subnet router on the host |

| Container | Job |
|---|---|
| `immich_server` | Web UI + API (port `2283`) |
| `immich_machine_learning` | Faces and smart search |
| `immich_redis` | Cache / job queue (Valkey) |
| `immich_postgres` | Database |

> Before, Immich ran in a 4 GB LXC. On bare metal it shares the full 32 GB, which is above Immich's 6-8 GB recommendation, so machine learning can stay on.

---

## Files

```
Immich/
├── README.md             # this file
├── docker-compose.yaml   # official v3.4.3 compose file + SELinux :Z labels
├── example.env           # my .env with the password replaced (copy to .env)
├── .gitignore            # keeps the real .env and data out of git
└── images/
    └── immich-web.png
```

---

## Setup

Do the [host setup](../host/) first (Podman, podman-compose, firewall, data drives).

### 1. Make the data folders

```sh
sudo mkdir -p /mnt/hdd1/immich
sudo mkdir -p /srv/immich/postgres
```

> If the HDD still has the photos from the Proxmox days, `/mnt/hdd1/immich` already exists and already has them. Don't delete it.

### 2. Create the `.env`

```sh
cd /opt/homelab-infra/Immich
cp example.env .env
vim .env
```

| Variable | What I set | Why |
|---|---|---|
| `UPLOAD_LOCATION` | `/mnt/hdd1/immich` | Photos go to the big HDD |
| `DB_DATA_LOCATION` | `/srv/immich/postgres` | Database on the SSD (faster, never a network share) |
| `TZ` | `Asia/Riyadh` | Correct times on photos |
| `IMMICH_VERSION` | `v3` | Stay on the 3.x line until I choose to upgrade |
| `DB_PASSWORD` | random | Letters and digits only, no symbols or spaces |

Generate a password:

```sh
sudo dnf install -y pwgen
pwgen -s 32 1
```

### 3. Start it

```sh
cd /opt/homelab-infra/Immich
sudo podman-compose up -d
sudo podman-compose ps
```

The first start pulls the images, so give it a few minutes. All four containers should show `healthy`.

> Every service has `restart: always`, and `podman-restart.service` (from the host setup) starts them again after a reboot.

### 4. Open the port

```sh
sudo firewall-cmd --permanent --add-port=2283/tcp
sudo firewall-cmd --reload
```

### 5. First login

Open `http://192.168.8.7:2283` and:

1. Create the admin account (the first user is the admin)
2. Go through the onboarding (theme, storage template, etc.)
3. In the phone app, set the server URL to `http://192.168.8.7:2283`, log in, and turn on **Backup**

> The old LXC was at `192.168.8.6`. If the phone app still points there, change the server URL.

### Coming from the old LXC

The photos live on the HDD, so they survive the move. The old **database** lived inside the LXC's disk, so it does not come over by itself. Immich keeps automatic database dumps in `UPLOAD_LOCATION/backups`. To get albums, faces and users back, restore the newest dump with the official guide: [Backup and restore](https://docs.immich.app/administration/backup-and-restore). Do this **before** creating a new admin account.

---

## Remote access

Nothing to install inside the container. The host's [Tailscale subnet router](../Tailscale/) advertises `192.168.8.0/24`, so `http://192.168.8.7:2283` works from anywhere on the tailnet, in the browser and in the phone app.

---

## Updating

Inside the same 3.x version (what `IMMICH_VERSION=v3` follows):

```sh
cd /opt/homelab-infra/Immich
sudo podman-compose pull
sudo podman-compose up -d
sudo podman image prune -f
```

> **Major upgrades (v3 → v4):** don't just change the version. Read the release notes first, back up, and get the new `docker-compose.yml` and `example.env` from the new release, because the database image changes between majors. Then add the `:Z` labels back.

---

## Backup

| What | Where | How |
|---|---|---|
| Photos and videos | `/mnt/hdd1/immich` | Copy to another drive, e.g. `sudo rsync -a /mnt/hdd1/immich/ /mnt/essd/backups/immich/` |
| Database dumps | `/mnt/hdd1/immich/backups` | Immich makes these automatically (Administration → Settings → Backup) |
| Config | `/opt/homelab-infra/Immich/.env` | Keep a copy somewhere safe (it has the DB password) |

> Photos and their backup on the same HDD is not a backup. Copy them to the SSD or the Pi NAS.

---

## Useful commands

```sh
# status of all containers
sudo podman-compose ps

# live logs of the server
sudo podman logs -f immich_server

# restart the stack
sudo podman-compose restart

# stop / start
sudo podman-compose down
sudo podman-compose up -d

# real RAM usage per container
sudo podman stats --no-stream
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `permission denied` on `/data` or the Postgres folder | SELinux label missing. Keep the `:Z` on the bind mounts, check with `sudo ausearch -m avc -ts recent` |
| Can't open `:2283` from another device | Port not open: `sudo firewall-cmd --permanent --add-port=2283/tcp` then `--reload` |
| Containers don't come back after a reboot | `sudo systemctl enable --now podman-restart.service` |
| `immich_machine_learning` keeps restarting | Check RAM with `sudo podman stats --no-stream`. Turn off machine learning in Administration → Settings if needed |
| Short-name image prompt | Images must be fully qualified (`ghcr.io/...`, `docker.io/...`). The compose file already is |
| `/mnt/hdd1` empty after reboot | The HDD isn't in `/etc/fstab`. See host setup step 3 |

---

## References

- [Immich install with Docker Compose](https://docs.immich.app/install/docker-compose)
- [Immich requirements](https://docs.immich.app/install/requirements)
- [Immich environment variables](https://docs.immich.app/install/environment-variables)
- [Immich backup and restore](https://docs.immich.app/administration/backup-and-restore)
- [Immich releases](https://github.com/immich-app/immich/releases)
- [podman-compose](https://github.com/containers/podman-compose)
