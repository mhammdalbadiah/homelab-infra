# BlackArch VM on Proxmox (VM 200)

![Arch Linux](https://img.shields.io/badge/Arch_Linux-x86__64-1793D1?logo=archlinux&logoColor=white)
![BlackArch](https://img.shields.io/badge/BlackArch-repo-000000)
![XFCE](https://img.shields.io/badge/XFCE-4-2284F2?logo=xfce&logoColor=white)
![Proxmox](https://img.shields.io/badge/Proxmox-VM-E57000?logo=proxmox&logoColor=white)

Documentation for the BlackArch virtual machine running on the Proxmox node `Mo-Prox-Server`. It's my penetration testing lab.

![Update](images/Arch-Update.png)

---

## Specs

| Resource | Value |
|---|---|
| VM ID | `200` |
| Host | `Mo-Prox-Server` |
| OS | Arch Linux (x86_64) + BlackArch repo |
| Desktop | XFCE4 |
| CPU | 6 cores |
| RAM | 12 GB |
| Disk | 80 GB |
| Interface | `ens18` |

---

## Files

```
BlackArch/
├── README.md            # this file
└── images/
    ├── Arch-Update.png
    └── Btop.png
```

---

## User setup (run as root)

### 1. Create the user and add it to the wheel group

```sh
useradd -m -G wheel,storage,power,network -s /usr/bin/bash homelab
passwd homelab
```

### 2. Give the wheel group sudo access

```sh
echo "%wheel ALL=(ALL:ALL) ALL" > /etc/sudoers.d/10-wheel
```

### 3. Lock the root password

```sh
passwd -l root
```

---

## btop

![btop](images/Btop.png)

```sh
# install btop
sudo yay -S btop
btop
```

---

## Useful commands

```sh
# update everything !
sudo pacman -Syu

# search BlackArch packages
pacman -Ss <tool_name>

# reboot the VM
sudo reboot

# shut it down
sudo shutdown now
```

---

## References

- [BlackArch Linux](https://blackarch.org/)
- [Arch Wiki: pacman](https://wiki.archlinux.org/title/Pacman)
- [Proxmox VE documentation](https://pve.proxmox.com/pve-docs/)
