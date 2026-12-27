# 🏠 Homelab Infrastructure

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![SELinux](https://img.shields.io/badge/SELinux-enforcing-CC0000)
![KVM](https://img.shields.io/badge/KVM-libvirt-FF6600)
![Tailscale](https://img.shields.io/badge/Tailscale-subnet_router-242424?logo=tailscale&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry_Pi-5-A22846?logo=raspberrypi&logoColor=white)

Production-grade self-hosted infrastructure running on bare-metal hardware in Riyadh, Saudi Arabia. Built for hands-on Cloud, DevOps, and Security engineering.

The main server used to run **Proxmox VE** with a pile of LXCs and VMs. It now runs **Fedora Server 45 on bare metal**, and every service is a **Podman** container started from its own `docker-compose.yaml` with **podman-compose**. One **Tailscale subnet router** on the host replaces the Tailscale-per-container setup.

Why the move: Fedora + Podman + SELinux + systemd is the RHEL world (RHCSA, OpenShift, Red Hat), Podman is daemonless and RHEL-native, and I don't like Debian-based systems (Proxmox is Debian underneath).

![Server Setup](images/Server-Setup.png)
![Inside the Case](images/Inside-Server-case.png)

---

## Contents

- [Services](#services)
- [Quick start](#quick-start)
- [Architecture](#architecture)
- [Hardware](#hardware)
- [Storage layout](#storage-layout)
- [Network](#network)
- [Repo layout](#repo-layout)
- [Tech stack](#tech-stack)
- [Roadmap](#roadmap)

---

## Services

Every service has its own folder with a `docker-compose.yaml` and a `README.md` (what it is, port, storage, how to start, update and back up).

| Service | What it does | Port | Runs as | Guide |
|---|---|---|---|---|
| Fedora host setup | Podman, podman-compose, firewalld, SELinux, drives, autostart | Cockpit `9090` | host | [host/](host/) |
| Tailscale | Subnet router for `192.168.8.0/24`, remote access to everything | — | host package | [Tailscale/](Tailscale/) |
| Immich | Photo and video backup (replaced Nextcloud) | `2283` | podman-compose | [Immich/](Immich/) |
| Uptime Kuma | Uptime monitoring | `3001` | podman-compose (Quadlet optional) | [Uptime-Kuma/](Uptime-Kuma/) |
| Node Exporter | Host metrics for Prometheus | `9100` | podman-compose | [Node-Exporter/](Node-Exporter/) |
| Prometheus | Metrics collection | `9091` | podman-compose | [Prometheus/](Prometheus/) |
| Grafana | Dashboards | `3000` | podman-compose | [Grafana/](Grafana/) |
| LocalStack | Local AWS emulator for cert practice | `4566` | podman-compose | [LocalStack/](LocalStack/) |
| GitLab CE | Git, CI/CD, registry | `8929`, SSH `2424` | podman-compose | [Gitlab/](Gitlab/) |
| BlackArch | Penetration testing VM | console in Cockpit | KVM/libvirt VM | [BlackArch/](BlackArch/) |

> **Prometheus is on `9091`**, not `9090`: Cockpit owns `9090` on this host.

No longer running: [Nextcloud](archive/Nextcloud/) (replaced by Immich).

---

## Quick start

On a fresh Fedora Server 45 install, as the admin user:

```sh
# 1. base setup: Podman, podman-compose, Cockpit, firewall ports, autostart, clone to /opt/homelab-infra
curl -fsSL https://raw.githubusercontent.com/mhammdalbadiah/homelab-infra/main/host/setup.sh -o /tmp/setup.sh
less /tmp/setup.sh
bash /tmp/setup.sh

# 2. mount the data drives (manual, needs your UUIDs): see host/README.md step 3

# 3. Tailscale subnet router: see Tailscale/README.md

# 4. copy each example.env to .env and set the passwords
cd /opt/homelab-infra/Immich
cp example.env .env
vim .env

# 5. start every stack
sudo /opt/homelab-infra/scripts/up-all.sh
```

`scripts/up-all.sh` skips any folder whose `example.env` hasn't been copied to `.env` yet, so nothing starts with a placeholder password. It also takes `pull` (update all) and `down` (stop all).

After a reboot, `podman-restart.service` brings back every container with `restart: always`.

---

## Architecture

```
┌────────────────────────────────────────────────────────────────────┐
│                        TP-Link TL-SG108E                           │
│                      Managed Gigabit Switch                        │
└──────┬──────────────────┬──────────────────┬───────────────────────┘
       │                  │                  │
       ▼                  ▼                  ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────────────────────┐
│  Raspberry   │  │   Clients    │  │   Xeon E5-2690 Server        │
│   Pi 5 4GB   │  │  (Remote)    │  │   Fedora Server 45           │
│              │  │ • Arch PC    │  │   8C/16T · 32GB DDR3 · X79   │
│ • Samba NAS  │  │ • MacBook    │  │   192.168.8.7                │
│ • PaperMC    │  │ • iPhone     │  │                              │
│ • OLED Mon.  │  │              │  │  Host                        │
│              │  │  Tailscale   │  │  ├─ Cockpit        :9090     │
│              │  │  (VPN in)    │  │  ├─ Tailscale subnet router  │
└──────────────┘  └──────────────┘  │  ├─ firewalld · SELinux      │
                                    │  └─ podman-restart.service   │
                                    │                              │
                                    │  Podman containers           │
                                    │  ├─ Immich (4 ctrs) :2283    │
                                    │  ├─ Uptime Kuma     :3001    │
                                    │  ├─ Node Exporter   :9100    │
                                    │  ├─ Prometheus      :9091    │
                                    │  ├─ Grafana         :3000    │
                                    │  ├─ LocalStack      :4566    │
                                    │  └─ GitLab CE  :8929 / :2424 │
                                    │                              │
                                    │  KVM / libvirt               │
                                    │  └─ BlackArch VM             │
                                    └──────────────────────────────┘
```

Remote access: every device on the tailnet reaches `192.168.8.0/24` through the server's Tailscale subnet router. No ports are open on the home router.

---

## Hardware

### Xeon server

| Component | Spec |
|-----------|------|
| CPU | Intel Xeon E5-2690 (8C/16T, 2.9GHz) |
| RAM | 32GB DDR3 Quad Channel |
| Motherboard | Machinist X79 (LGA 2011), no IPMI, no dedicated GPU |
| PSU | Corsair CV650 |
| OS drive | 128GB internal SSD |
| Data drive | 465GB HDD |
| Fast storage | 232GB SSK portable SSD (USB) |
| OS | Fedora Server 45 |

### Raspberry Pi 5: edge node

| Component | Spec |
|-----------|------|
| Model | Raspberry Pi 5 (4GB RAM) |
| Role | Samba NAS, PaperMC Minecraft server, OLED stats display |
| Network | LAN (via switch), reachable remotely through the server's Tailscale subnet router |
| Display | SSD1306 OLED, custom Arabic Matrix rain |

> The Pi is its own box and isn't set up from this repo.

---

## Storage layout

```
Xeon server (Fedora Server 45)
├── sda: 128GB internal SSD (LVM)
│   ├── /            110 GiB xfs   Fedora, container images, named volumes
│   │   ├── /srv/immich/postgres   Immich database
│   │   └── /srv/gitlab/           GitLab config, logs, data
│   ├── /boot        2 GiB
│   └── /boot/efi    600 MiB
├── sdb: 465GB HDD ──────────────── /mnt/hdd1
│   ├── immich/                    photos and videos (+ Immich DB dumps)
│   └── backups/                   volume exports, GitLab backups, VM copies
└── sdc: 232GB SSK SSD (USB) ────── /mnt/essd
    └── libvirt/                   BlackArch VM disk and ISO

Raspberry Pi 5
└── 250GB SSD                      Samba share, PaperMC world
```

Small app data (Uptime Kuma, Prometheus, Grafana, LocalStack) lives in Podman **named volumes** on the OS SSD. Big or important data uses **bind mounts** with SELinux `:Z` labels.

---

## Network

| Item | Value |
|---|---|
| LAN | `192.168.8.0/24` |
| Server | `192.168.8.7` (static) |
| Switch | TP-Link TL-SG108E (VLAN, QoS, IGMP, LAG capable) |
| Remote access | Tailscale subnet router on the server |
| Firewall | firewalld on the server, only the service ports are open |

---

## Repo layout

```
homelab-infra/
├── README.md               # this file
├── host/                   # Fedora Server 45 base setup (+ setup.sh)
├── scripts/up-all.sh       # start / update / stop every stack
├── Tailscale/              # subnet router on the host
├── Immich/                 # docker-compose.yaml + example.env + README
├── Uptime-Kuma/            # docker-compose.yaml + optional Quadlet + README
├── Node-Exporter/          # docker-compose.yaml + README
├── Prometheus/             # docker-compose.yaml + prometheus.yml + README
├── Grafana/                # docker-compose.yaml + example.env + provisioning + README
├── LocalStack/             # docker-compose.yaml + example.env + README
├── Gitlab/                 # docker-compose.yaml + example.env + README
├── BlackArch/              # KVM/libvirt VM guide (no compose, it's a VM)
├── archive/                # retired guides (Nextcloud)
└── images/
```

Secrets never go in git: each stack reads a `.env` (gitignored) copied from its `example.env`.

---

## Tech stack

```
OS                Fedora Server 45 · Arch Linux / BlackArch (VM) · Raspberry Pi OS
Containers        Podman (rootful) · podman-compose · Quadlet · Cockpit Podman
Virtualization    KVM/QEMU · libvirt · Cockpit Machines
Security          SELinux (enforcing) · firewalld · BlackArch (pentest lab)
Monitoring        Prometheus · Grafana · Node Exporter · Uptime Kuma
CI/CD             GitLab CE
Networking        Tailscale (subnet router)
Cloud sim         LocalStack (AWS)
Storage           Immich · Samba NAS (Pi)
Shell             Nushell · Bash
```

---

## Roadmap

Planned, not running yet:

- Kubernetes lab for CKA practice (k3s or kubeadm), then OpenShift (OKD) for EX280
- GitOps with ArgoCD, pipelines with Tekton
- Pi-hole, Nginx Proxy Manager, MinIO
- Terraform and Ansible for the host setup
- Node Exporter on the Raspberry Pi (scrape job already in [prometheus.yml](Prometheus/prometheus.yml))
