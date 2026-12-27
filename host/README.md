# Fedora Server 45 host setup

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![SELinux](https://img.shields.io/badge/SELinux-enforcing-CC0000)
![Cockpit](https://img.shields.io/badge/Cockpit-9090-0066CC)

This is the base install every service in this repo runs on. Proxmox is gone: the Xeon box now runs **Fedora Server 45 on bare metal**, and every service is a **Podman** container started with **podman-compose**.

Why I moved off Proxmox:

- I don't like Debian-based systems, and Proxmox is Debian underneath
- With LXC I needed Tailscale in every container. Now one Tailscale on the host is a subnet router for the whole LAN
- Fedora + Podman + SELinux is the same world as RHEL and OpenShift, which is where my career is going (RHCSA, EX280, Red Hat)

---

## Specs

| Item | Value |
|---|---|
| Hostname | `homelab` (change to yours) |
| LAN IP | `192.168.8.7` (static) |
| Admin user | `DevOps` (wheel group) |
| Timezone | `Asia/Riyadh` |
| Web admin | Cockpit at `https://192.168.8.7:9090` |
| Runtime | Podman (rootful) + podman-compose |
| Autostart | `podman-restart.service` (starts every container with `restart: always`) |
| Firewall | firewalld, default zone `FedoraServer` |
| SELinux | enforcing (bind mounts use `:Z`) |

> Port `9090` belongs to **Cockpit** on this box. That's why Prometheus runs on `9091` here.

---

## Files

```
host/
├── README.md        # this file
└── setup.sh         # runs steps 2-6 in one go (read it before running)
```

---

## 1. Install Fedora Server 45

Already done. Notes from my install, in case I have to do it again:

- The Machinist X79 board freezes at POST (A2/A3) on USB sticks written with raw `dd`. What worked: GPT-partition the SSK portable SSD on the Mac with `diskutil`, extract the ISO onto it with `7zz`, and fix the `LABEL` in `EFI/BOOT/grub.cfg`
- If the internal SSD has leftovers from an old `dd`, wipe it from the Anaconda shell: `wipefs -a /dev/sda` then `parted /dev/sda mklabel gpt`
- Partitioning (LVM): `/` 110 GiB xfs, `/boot` 2 GiB, `/boot/efi` 600 MiB
- Create the `DevOps` user as administrator, timezone `Asia/Riyadh`

---

## 2. Update and install the base packages

Run everything as the `DevOps` user. Commands are written one per line, so they work the same in Bash and Nushell.

```sh
sudo dnf upgrade --refresh -y
sudo dnf install -y podman podman-compose cockpit cockpit-podman cockpit-storaged vim git btop policycoreutils-python-utils
sudo systemctl enable --now cockpit.socket
```

| Package | Why |
|---|---|
| `podman` | Container engine (daemonless, RHEL-native) |
| `podman-compose` | Runs the `docker-compose.yaml` file in each service folder |
| `cockpit-podman` | Containers tab in Cockpit |
| `cockpit-storaged` | Manage disks and mounts from Cockpit |
| `policycoreutils-python-utils` | `semanage`, for SELinux labels on the data drives |

Check:

```sh
podman --version
podman-compose --version
```

---

## 3. Mount the data drives

| Device | Size | Mount | Used for |
|---|---|---|---|
| `sda` (internal SSD) | 128 GB | `/` | Fedora, container images, named volumes, databases |
| `sdb` (internal HDD) | 465 GB | `/mnt/hdd1` | Immich photos, backups |
| `sdc` (SSK portable SSD, USB) | 232 GB | `/mnt/essd` | BlackArch VM disk, extra fast storage |

> These are the same mount points the Proxmox host used. Device names (`sdb`, `sdc`) can change between boots, so `/etc/fstab` uses UUIDs.

Find the UUIDs and filesystem types:

```sh
lsblk -f
```

Create the mount points:

```sh
sudo mkdir -p /mnt/hdd1
sudo mkdir -p /mnt/essd
```

Add them to `/etc/fstab` (use your UUIDs and filesystem type, mine are `ext4`):

```
UUID=<hdd-uuid>   /mnt/hdd1  ext4  defaults,nofail  0 2
UUID=<essd-uuid>  /mnt/essd  ext4  defaults,nofail  0 2
```

> `nofail` lets the server still boot if the USB SSD is unplugged.

Mount and check:

```sh
sudo systemctl daemon-reload
sudo mount -a
df -h /mnt/hdd1 /mnt/essd
```

---

## 4. Turn on container autostart

Every compose file uses `restart: always`. Podman has no daemon, so something has to start those containers after a reboot. That's `podman-restart.service`:

```sh
sudo systemctl enable --now podman-restart.service
```

> Only `restart: always` is picked up by it. `unless-stopped` is **not**, so don't use it in the compose files.

Also enable the Podman API socket. LocalStack and lazydocker need it:

```sh
sudo systemctl enable --now podman.socket
```

---

## 5. Open the firewall ports

Fedora Server's default zone only allows SSH and Cockpit. Open the ports the services use:

```sh
sudo firewall-cmd --permanent --add-port=2283/tcp       # Immich
sudo firewall-cmd --permanent --add-port=3001/tcp       # Uptime Kuma
sudo firewall-cmd --permanent --add-port=9091/tcp       # Prometheus
sudo firewall-cmd --permanent --add-port=9100/tcp       # Node Exporter
sudo firewall-cmd --permanent --add-port=3000/tcp       # Grafana
sudo firewall-cmd --permanent --add-port=4566/tcp       # LocalStack
sudo firewall-cmd --permanent --add-port=8929/tcp       # GitLab web
sudo firewall-cmd --permanent --add-port=2424/tcp       # GitLab SSH
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

Only open the ones for services you actually run.

---

## 6. Get this repo onto the server

All stacks run from one clone in `/opt/homelab-infra`:

```sh
sudo git clone https://github.com/mhammdalbadiah/homelab-infra.git /opt/homelab-infra
sudo chown -R DevOps:DevOps /opt/homelab-infra
```

Each service folder has its own README. The pattern is always the same:

```sh
cd /opt/homelab-infra/<Service>
cp example.env .env          # only if the folder has an example.env
vim .env                     # set the passwords
sudo podman-compose up -d
sudo podman-compose ps
```

To start every stack at once (skips folders with no `docker-compose.yaml`):

```sh
sudo /opt/homelab-infra/scripts/up-all.sh
```

---

## 7. Tailscale subnet router

One Tailscale install on the host gives remote access to every service and to the whole `192.168.8.0/24` LAN (the Pi included). See [Tailscale/](../Tailscale/).

---

## 8. lazydocker (optional)

lazydocker talks to the Docker API, and Podman's socket speaks it. Install it (it isn't in Fedora's repos):

```sh
curl -fsSL https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh -o /tmp/lazydocker-install.sh
less /tmp/lazydocker-install.sh
bash /tmp/lazydocker-install.sh
```

Point it at the rootful Podman socket:

```sh
# works the same in Bash and Nushell
sudo env DOCKER_HOST=unix:///run/podman/podman.sock ~/.local/bin/lazydocker
```

> Cockpit's **Podman containers** tab does the same thing from the browser.

---

## SELinux notes

SELinux stays **enforcing**. Three rules cover everything in this repo:

| Case | What to do |
|---|---|
| Bind mount a host folder into one container | Add `:Z` (private label), e.g. `/mnt/hdd1/immich:/data:Z` |
| Bind mount a folder shared by several containers | Use lowercase `:z` (shared label) |
| A container must read the whole host (Node Exporter) or the Podman socket (LocalStack) | `security_opt: [label=disable]` for that one container |

Never put `:Z` on system paths like `/`, `/etc` or `/home`: it relabels them and can break the host.

If something gets `permission denied` on a mount:

```sh
sudo ausearch -m avc -ts recent
```

---

## Useful commands

```sh
# every container on the box
sudo podman ps -a

# real memory/CPU per container
sudo podman stats --no-stream

# disk used by images, containers and volumes
sudo podman system df

# remove unused images
sudo podman image prune -f

# list named volumes
sudo podman volume ls
```

---

## References

- [Fedora Server documentation](https://docs.fedoraproject.org/en-US/fedora-server/)
- [Podman documentation](https://docs.podman.io/)
- [podman-compose](https://github.com/containers/podman-compose)
- [podman-restart.service](https://docs.podman.io/en/latest/markdown/podman-start.1.html)
- [firewalld](https://firewalld.org/documentation/)
- [SELinux and container volumes](https://docs.podman.io/en/latest/markdown/podman-run.1.html#volume-v-source-volume-host-dir-container-dir-options)
- [Cockpit](https://cockpit-project.org/)
