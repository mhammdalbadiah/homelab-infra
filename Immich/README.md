# Immich on Fedora 44 LXC (Docker Compose)

![Fedora](https://img.shields.io/badge/Fedora-44-51A2DA?logo=fedora&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Proxmox](https://img.shields.io/badge/Proxmox-LXC-E57000?logo=proxmox&logoColor=white)
![Immich](https://img.shields.io/badge/Immich-v3.4.3-4250AF?logo=immich&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-VPN-242424?logo=tailscale&logoColor=white)

My self-hosted photo and video library. Basically my own Google Photos: the phone app backs up the camera roll automatically, and everything stays on my own hardware.

![Immich web UI](images/immich-web.png)

> The map in the screenshot is blurred on purpose, because it shows where my photos were taken.

---

## Why Immich (and why I removed Nextcloud)

I used to run [Nextcloud](../Nextcloud./) for my files and photo backup. It worked, but it was **too heavy** for what I actually used it for, and it runs on **PHP** (Apache + PHP + MariaDB), which I didn't want to keep maintaining just for photos.

Immich is built only for photos and videos, so it does that one job really well:

- Automatic backup from the phone app (iOS and Android)
- Fast timeline, albums, sharing and favorites
- Face recognition, smart search ("beach", "car", ...) and a map of where photos were taken
- Runs as a few Docker containers, so installing and updating is just `docker compose`

So I installed Immich and removed Nextcloud.

---

## Specs

| Resource | Value |
|---|---|
| Host | Proxmox VE |
| Container | LXC, CT `105` |
| OS | Fedora 44 |
| Cores | 4 |
| RAM | 4 GB |
| Root disk | on the HDD (`hdd1`) |
| Photos | 465 GB HDD, bind-mounted at `/mnt/photos` |
| LAN IP | `192.168.8.6` |
| Runtime | Docker + Docker Compose |
| Web port | `2283` |
| Remote access | Tailscale |

> ⚠️ **Heads up from the official docs:**
>
> - Immich recommends **6 GB RAM minimum (8 GB recommended)**. On 4 GB it can run with machine learning (faces, smart search) turned off. If it gets slow or the machine-learning container gets killed, give the CT more RAM.
> - Immich says Docker inside LXC is **not officially recommended** (a full VM is the supported way). It works fine for me in an LXC, but if something weird happens, that's the first thing to suspect.

---

## Files

```
Immich/
├── README.md            # this file, full setup walkthrough
├── docker-compose.yml   # official compose file from the v3.4.3 release
├── example.env          # my .env with secrets replaced (copy to .env)
├── .gitignore           # keeps the real .env and data out of git
└── images/
    └── immich-web.png
```

---

## Setup

### 1. Download the Fedora template (Proxmox host)

```sh
# refresh the template list
pveam update

# find the Fedora 44 template name
pveam available --section system | grep fedora

# download it (use the exact name from the command above)
pveam download local fedora-44-default_<version>_amd64.tar.xz
```

### 2. Create the container

From the Proxmox UI hit **Create CT** and use:

- Template: Fedora 44
- Hostname: `immich`
- Cores: `4`, RAM: `4096` MB
- Root disk on the HDD storage
- Static IP on the LAN (mine is `192.168.8.6`)

Don't start it yet.

### 3. Enable nesting (needed for Docker in LXC)

On the **Proxmox host**:

```sh
pct set 105 --features nesting=1,keyctl=1
```

### 4. Bind mount the photos folder from the HDD

The HDD is mounted on the host at `/mnt/hdd1`. I pass a folder from it into the container at `/mnt/photos`, so Immich writes photos to the big drive and not the small container disk.

```sh
# make the folder on the host (adjust the name to yours)
mkdir -p /mnt/hdd1/immich

# mp0 = first mount point
# /mnt/hdd1/immich = path on the Proxmox HOST
# mp=/mnt/photos   = where it shows up INSIDE the container
pct set 105 -mp0 /mnt/hdd1/immich,mp=/mnt/photos
```

> **Unprivileged CT and permissions:** in an unprivileged container, root inside the CT is UID `100000` on the host. If Immich gets "permission denied" on `/mnt/photos`, give that UID the folder on the host:
>
> ```sh
> chown -R 100000:100000 /mnt/hdd1/immich
> ```

Now start the container:

```sh
pct start 105
```

### 5. Install Docker (inside the container)

From Docker's official Fedora guide:

```sh
# update first
sudo dnf upgrade -y

# add Docker's repo
sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo

# install Docker Engine + the compose plugin
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# start Docker now and on every boot
sudo systemctl enable --now docker

# check it works
sudo docker run hello-world
docker compose version
```

> Use `docker compose` (with a space), not the old `docker-compose`.

### 6. Get the Immich files

Make a folder for the compose stack and download the **official** files from the Immich release:

```sh
mkdir -p ~/immich-app
cd ~/immich-app

# latest release (what the official guide uses)
wget -O docker-compose.yml https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml
wget -O .env https://github.com/immich-app/immich/releases/latest/download/example.env
```

> I'm on **v3.4.3**. Immich **v4** is out now and its compose file is different (new Postgres version). To install exactly what I run, swap `latest/download` for `download/v3.4.3` in the two links, or just copy `docker-compose.yml` and `example.env` from this folder:
>
> ```sh
> git clone https://github.com/mhammdalbadiah/homelab-infra.git
> cp homelab-infra/Immich/docker-compose.yml ~/immich-app/
> cp homelab-infra/Immich/example.env ~/immich-app/.env
> ```

### 7. Edit `.env`

```sh
vim .env
```

| Variable | What I set | Why |
|---|---|---|
| `UPLOAD_LOCATION` | `/mnt/photos` | Photos go to the HDD bind mount |
| `DB_DATA_LOCATION` | `./postgres` | Database stays on the container's local disk (never a network share) |
| `TZ` | `Asia/Riyadh` | Correct times on photos |
| `IMMICH_VERSION` | `v3` | Stay on the 3.x line until I choose to upgrade |
| `DB_PASSWORD` | random | Letters and digits only, no symbols or spaces |

Generate a password:

```sh
sudo dnf install -y pwgen
pwgen -s 32 1
```

> If the database ends up on an HDD (my root disk is on the HDD), the compose file has a `DB_STORAGE_TYPE: 'HDD'` line in the `database` section you can uncomment.

### 8. Start it

```sh
cd ~/immich-app
sudo docker compose up -d

# all 4 containers should show "healthy" after a minute or two
sudo docker compose ps
```

The first start pulls the images, so give it a few minutes.

| Container | Job |
|---|---|
| `immich_server` | Web UI + API (port `2283`) |
| `immich_machine_learning` | Faces and smart search |
| `immich_redis` | Cache / job queue (Valkey) |
| `immich_postgres` | Database |

### 9. First login

Open `http://192.168.8.6:2283` and:

1. Create the admin account (the first user is the admin)
2. Go through the onboarding (theme, storage template, etc.)
3. Install the **Immich** app on the phone, enter the server URL, log in, and turn on **Backup** for the camera roll

---

## Tailscale (remote access)

I reach Immich from outside the house over Tailscale, so I don't open any ports on my router. Steps from Tailscale's official guide for unprivileged LXC:

### 1. Give the container the TUN device (Proxmox host)

Tailscale needs `/dev/net/tun`, which an unprivileged LXC doesn't have by default.

**Option A, Proxmox UI:** Container → **Resources** → **Add** → **Device Passthrough** → Device Path `/dev/net/tun`.

**Option B, CLI:**

```sh
pct set 105 --dev0 /dev/net/tun
```

> If `dev0` is already used on this CT, use the next free number (`dev1`, ...).

**Option C, config file** (`/etc/pve/lxc/105.conf`), add:

```
lxc.cgroup2.devices.allow: c 10:200 rwm
lxc.mount.entry: /dev/net/tun dev/net/tun none bind,create=file
```

Then restart the container:

```sh
pct reboot 105
```

### 2. Install Tailscale (inside the container)

```sh
curl -fsSL https://tailscale.com/install.sh | sh
sudo systemctl enable --now tailscaled

# log in (opens a link to approve the device)
sudo tailscale up

# the container's tailnet IP (100.x.x.x)
tailscale ip -4
```

### 3. Connect

Use `http://<tailscale-ip>:2283` in the browser and in the phone app (or the MagicDNS name, e.g. `http://immich:2283`). Now backup works from anywhere as long as the phone is on Tailscale.

---

## Updating

Inside the same 3.x version (what `IMMICH_VERSION=v3` follows):

```sh
cd ~/immich-app
sudo docker compose pull
sudo docker compose up -d
sudo docker image prune -f   # remove the old images
```

> **Major upgrades (v3 → v4):** don't just change the version. Read the release notes first, back up, and get the new `docker-compose.yml` and `example.env` from the new release, because the database image changes between majors.

---

## Backup

- Easiest: schedule a Proxmox backup of the whole CT (Datacenter → Backup → Add).
- The photos themselves live on the HDD at `/mnt/hdd1/immich` on the host, so back up that folder too.
- Immich also makes automatic database dumps inside the upload folder (`/mnt/photos/backups`).

---

## Useful commands

```sh
# status of all containers
sudo docker compose ps

# live logs of the server
sudo docker compose logs -f immich-server

# restart the stack
sudo docker compose restart

# stop / start
sudo docker compose down
sudo docker compose up -d

# real RAM usage per container
sudo docker stats --no-stream
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Docker won't start containers / permission errors on start | Nesting is off. Run `pct set 105 --features nesting=1,keyctl=1` on the host and reboot the CT |
| `permission denied` on `/mnt/photos` | Unprivileged CT UID mapping. `chown -R 100000:100000 /mnt/hdd1/immich` on the host |
| `unknown shorthand flag: 'd'` | You're using old `docker-compose`. Install the official Docker packages and use `docker compose` |
| Error about `healthcheck.start_interval` | Docker Engine is older than v25. Update Docker, or comment that line out in the `database` section |
| `immich_machine_learning` keeps restarting | Not enough RAM. Give the CT more RAM, or turn off machine learning in Administration → Settings |
| Tailscale: `/dev/net/tun does not exist` | TUN passthrough missing. Do step 1 of the Tailscale section and reboot the CT |

---

## References

- [Immich install with Docker Compose](https://docs.immich.app/install/docker-compose)
- [Immich requirements](https://docs.immich.app/install/requirements)
- [Immich environment variables](https://docs.immich.app/install/environment-variables)
- [Immich releases](https://github.com/immich-app/immich/releases)
- [Docker Engine on Fedora](https://docs.docker.com/engine/install/fedora/)
- [Tailscale in LXC containers](https://tailscale.com/docs/features/containers/lxc/lxc-unprivileged)
- [Proxmox LXC documentation](https://pve.proxmox.com/wiki/Linux_Container)
