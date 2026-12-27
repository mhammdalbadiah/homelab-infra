# Tailscale subnet router on the Fedora host

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-subnet_router-242424?logo=tailscale&logoColor=white)

Remote access to the whole homelab without opening a single port on the router.

On Proxmox every LXC needed its own Tailscale (plus the `/dev/net/tun` passthrough hack). Now Tailscale runs **once, on the host**, as a **subnet router**: it advertises `192.168.8.0/24`, so from my Mac, Arch PC or iPhone I can reach every service on the server **and** the Raspberry Pi with their normal LAN IPs.

| Item | Value |
|---|---|
| Runs on | Fedora host (not a container) |
| Install | Official Tailscale repo, `dnf` |
| Advertised route | `192.168.8.0/24` |
| Service | `tailscaled.service` |

> No `docker-compose.yaml` here on purpose. A subnet router needs the host's network stack and IP forwarding, so the package on the host is the clean way to run it.

---

## Setup

### 1. Add the repo and install

```sh
sudo dnf config-manager addrepo --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo
sudo dnf install -y tailscale
sudo systemctl enable --now tailscaled
```

### 2. Turn on IP forwarding

A subnet router forwards packets between the tailnet and the LAN, so the kernel has to allow it:

```sh
echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/99-tailscale.conf
echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
```

### 3. Allow masquerading in firewalld

```sh
sudo firewall-cmd --permanent --add-masquerade
sudo firewall-cmd --reload
```

### 4. Bring it up and advertise the LAN

```sh
sudo tailscale up --advertise-routes=192.168.8.0/24
```

It prints a login link. Open it and approve the machine.

### 5. Approve the route

In the [Tailscale admin console](https://login.tailscale.com/admin/machines): open the server, **Edit route settings**, tick `192.168.8.0/24`.

> Also turn on **Disable key expiry** for the server, so it doesn't drop off the tailnet every few months.

### 6. Check it

```sh
tailscale status
tailscale ip -4
```

From another device on Tailscale (away from home):

```sh
ping 192.168.8.7
```

Then open any service by its LAN address, like `http://192.168.8.7:2283` for Immich.

> On Linux clients, accept the advertised route: `sudo tailscale up --accept-routes`. macOS, iOS and Windows accept it by default.

---

## Useful commands

```sh
# who's on the tailnet
tailscale status

# test the path to another node
tailscale ping <machine-name>

# logs
sudo journalctl -u tailscaled -f

# update
sudo dnf upgrade -y tailscale
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Route shows as "awaiting approval" | Approve it in the admin console (step 5) |
| Can reach `192.168.8.7` but not the Pi | IP forwarding is off or masquerade is missing. Redo steps 2 and 3 |
| Warning about UDP GRO forwarding | Optional performance tweak, see Tailscale's "performance best practices" page |
| Linux laptop can't see the LAN | Run `sudo tailscale up --accept-routes` on the laptop |

---

## References

- [Install Tailscale on Fedora](https://tailscale.com/kb/1050/install-fedora)
- [Subnet routers](https://tailscale.com/kb/1019/subnets)
