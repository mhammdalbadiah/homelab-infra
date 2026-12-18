# GitLab CE on Debian LXC

![Debian](https://img.shields.io/badge/Debian-LXC-A81D33?logo=debian&logoColor=white)
![GitLab](https://img.shields.io/badge/GitLab-CE-FC6D26?logo=gitlab&logoColor=white)
![Proxmox](https://img.shields.io/badge/Proxmox-LXC-E57000?logo=proxmox&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-VPN-242424?logo=tailscale&logoColor=white)

Self-hosted GitLab Community Edition running in an LXC container on Proxmox, reachable over Tailscale.

Based on the official guide: [GitLab install on Debian (Community Edition)](https://docs.gitlab.com/install/package/debian/?tab=Community%20Edition)

| Component | Choice |
|---|---|
| Host | Proxmox VE |
| Container | LXC (Debian) |
| Install method | Official `gitlab-ce` package |
| Editor | Vim |
| Remote access | Tailscale |

---

## Setup

### 1. Install curl

```sh
apt update && apt install -y curl
```

### 2. Install sudo

```sh
apt update && apt install -y sudo
```

### 3. Create a new user

```sh
adduser --allow-bad-names <username>
```

### 4. Add the user to the sudo group

```sh
usermod -aG sudo <username>
groups <username>
```

Then exit the root user and log in with the new user.

### 5. Install GitLab

```sh
curl --location "https://packages.gitlab.com/install/repositories/gitlab/gitlab-ce/script.deb.sh" | sudo bash
sudo EXTERNAL_URL="http://<your-ip>" apt install -y gitlab-ce
```

### 6. Install Vim (because why not ?)

```sh
sudo apt install vim
```

### 7. Fix the config if something goes wrong

```sh
sudo vim /etc/gitlab/gitlab.rb
```

| Find | Change to |
|---|---|
| `external_url 'GENERATED_EXTERNAL_URL'` | `external_url 'https://<your-ip>/'` |
| `# postgresql['enable'] = true` | `postgresql['enable'] = true` (remove the `#`) |

> To save and exit Vim: press `Esc`, then type `:wq`.

### 8. Apply the new config

```sh
sudo gitlab-ctl reconfigure
```

### 9. Check the status

```sh
sudo gitlab-ctl status
```

If some services aren't running, restart them:

```sh
sudo gitlab-ctl restart
```

---

## Tailscale

### 1. Install it

```sh
curl -fsSL https://tailscale.com/install.sh | sh
```

### 2. If it fails, give the CT the TUN device

On the **Proxmox host**, open the container's config:

```sh
vim /etc/pve/lxc/101.conf
```

Add these lines at the bottom:

```sh
lxc.cgroup2.devices.allow: c 10:200 rwm
lxc.mount.entry: /dev/net/tun dev/net/tun none bind,create=file
```

### 3. Start Tailscale

Back inside the CT:

```sh
sudo systemctl restart tailscaled
sudo tailscale up
```

---

## Useful commands

```sh
# status of all GitLab services
sudo gitlab-ctl status

# restart everything
sudo gitlab-ctl restart

# re-apply /etc/gitlab/gitlab.rb after editing it
sudo gitlab-ctl reconfigure
```

---

## References

- [GitLab install on Debian](https://docs.gitlab.com/install/package/debian/?tab=Community%20Edition)
- [Tailscale in LXC containers](https://tailscale.com/docs/features/containers/lxc/lxc-unprivileged)
- [Proxmox LXC documentation](https://pve.proxmox.com/wiki/Linux_Container)
