# GitLab CE on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![GitLab](https://img.shields.io/badge/GitLab-CE-FC6D26?logo=gitlab&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-subnet_router-242424?logo=tailscale&logoColor=white)

Self-hosted GitLab Community Edition: Git repos, CI/CD pipelines and a container registry on my own hardware. Good for practicing CI/CD the way companies run it.

On Proxmox this was the Omnibus `gitlab-ce` apt package in a Debian LXC. Now it's the official GitLab container (same Omnibus inside), so there's no OS to maintain for it.

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Image | `docker.io/gitlab/gitlab-ce` |
| Web UI | `http://192.168.8.7:8929` |
| Git over SSH | port `2424` (the host's own SSH keeps `22`) |
| Data | `/srv/gitlab/{config,logs,data}` on the internal SSD |
| RAM | 4 GB minimum, more is better |

> Based on the official guide: [Install GitLab in a Docker container](https://docs.gitlab.com/install/docker/installation/). It's written for Docker Compose, and the same file works with podman-compose.

---

## Files

```
Gitlab/
├── README.md             # this file
├── docker-compose.yaml   # GitLab CE, web on 8929, SSH on 2424
├── example.env           # version, address, first root password (copy to .env)
└── .gitignore            # keeps the real .env out of git
```

---

## Setup

Do the [host setup](../host/) first.

### 1. Make the data folders

```sh
sudo mkdir -p /srv/gitlab/config
sudo mkdir -p /srv/gitlab/logs
sudo mkdir -p /srv/gitlab/data
```

### 2. Create the `.env`

```sh
cd /opt/homelab-infra/Gitlab
cp example.env .env
vim .env
```

| Variable | What I set | Why |
|---|---|---|
| `GITLAB_VERSION` | `latest` | Or pin a tag to control upgrades |
| `GITLAB_HOSTNAME` | `gitlab.homelab` | Container hostname |
| `GITLAB_HOST_IP` | `192.168.8.7` | Used in clone links and `external_url` |
| `GITLAB_ROOT_PASSWORD` | random | First `root` login. Only read on the very first start |

### 3. Start it

```sh
sudo podman-compose up -d
sudo podman logs -f gitlab
```

The first start takes **5-10 minutes** (it configures everything inside). Wait until `sudo podman-compose ps` shows `healthy`.

### 4. Open the ports

```sh
sudo firewall-cmd --permanent --add-port=8929/tcp
sudo firewall-cmd --permanent --add-port=2424/tcp
sudo firewall-cmd --reload
```

### 5. First login

Open `http://192.168.8.7:8929` and log in as `root` with `GITLAB_ROOT_PASSWORD`.

If you didn't set it, GitLab made one (valid for 24 hours):

```sh
sudo podman exec -it gitlab grep 'Password:' /etc/gitlab/initial_root_password
```

Then: **Admin → Settings → General → Sign-up restrictions**, turn off sign-ups.

### 6. Clone over SSH

Add your SSH key in **Preferences → SSH Keys**, then:

```sh
git clone ssh://git@192.168.8.7:2424/<user>/<repo>.git
```

---

## Changing the config

Everything that was in `/etc/gitlab/gitlab.rb` on the LXC is now in `GITLAB_OMNIBUS_CONFIG` in the compose file. Edit it, then recreate the container:

```sh
sudo podman-compose up -d
```

You can still edit `/srv/gitlab/config/gitlab.rb` directly and apply it:

```sh
sudo podman exec -it gitlab gitlab-ctl reconfigure
```

> `GITLAB_OMNIBUS_CONFIG` wins over `gitlab.rb` for the same setting, so keep each setting in one place.

---

## Updating

Back up first. Then:

```sh
cd /opt/homelab-infra/Gitlab
sudo podman-compose pull
sudo podman-compose up -d
sudo podman logs -f gitlab
```

> Don't jump several major versions at once. GitLab has required upgrade stops, see the [upgrade path tool](https://gitlab-com.gitlab.io/support/toolbox/upgrade-path/).

---

## Backup

```sh
# app data (repos, issues, CI, users)
sudo podman exec -t gitlab gitlab-backup create

# the backup lands in /srv/gitlab/data/backups/ on the host
sudo ls /srv/gitlab/data/backups/
```

Also copy these two files, because the backup doesn't include them and you can't restore without them:

```sh
sudo mkdir -p /mnt/hdd1/backups/gitlab
sudo cp /srv/gitlab/config/gitlab.rb /mnt/hdd1/backups/gitlab/
sudo cp /srv/gitlab/config/gitlab-secrets.json /mnt/hdd1/backups/gitlab/
```

---

## Useful commands

```sh
# status of all GitLab services inside the container
sudo podman exec -it gitlab gitlab-ctl status

# restart everything inside
sudo podman exec -it gitlab gitlab-ctl restart

# health check
curl -s http://localhost:8929/-/health

# RAM usage
sudo podman stats --no-stream gitlab
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `502` page right after starting | Still booting. Wait and watch `sudo podman logs -f gitlab` |
| `permission denied` on `/srv/gitlab/...` | SELinux label. Keep the `:Z` on the three mounts |
| Clone links show the wrong address | Fix `GITLAB_HOST_IP` in `.env`, then `sudo podman-compose up -d` |
| SSH clone hangs | Port `2424` isn't open, or you used `22`. Use `ssh://git@192.168.8.7:2424/...` |
| Box gets slow | GitLab wants 4 GB+. Check `sudo podman stats --no-stream` |

---

## References

- [GitLab in a Docker container](https://docs.gitlab.com/install/docker/installation/)
- [Configure GitLab in Docker](https://docs.gitlab.com/install/docker/configuration/)
- [Back up GitLab in Docker](https://docs.gitlab.com/install/docker/backup/)
- [GitLab upgrade path](https://gitlab-com.gitlab.io/support/toolbox/upgrade-path/)
