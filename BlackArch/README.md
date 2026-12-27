# BlackArch VM on Fedora Server 45 (KVM + libvirt)

![Arch Linux](https://img.shields.io/badge/Arch_Linux-x86__64-1793D1?logo=archlinux&logoColor=white)
![BlackArch](https://img.shields.io/badge/BlackArch-repo-000000)
![XFCE](https://img.shields.io/badge/XFCE-4-2284F2?logo=xfce&logoColor=white)
![KVM](https://img.shields.io/badge/KVM-libvirt-FF6600)
![Cockpit](https://img.shields.io/badge/Cockpit-Machines-0066CC)

My penetration testing lab: Arch Linux with the BlackArch repo (2800+ security tools) and XFCE4.

This one is a **full VM, not a container**, so there's no `docker-compose.yaml` here. On Proxmox it was VM 200. Fedora has the same KVM/QEMU underneath, managed with **libvirt** and the **Cockpit Machines** page instead of the Proxmox UI.

![Update](images/Arch-Update.png)

---

## Specs

| Item | Value |
|---|---|
| Host | Fedora Server 45 (`192.168.8.7`) |
| Hypervisor | KVM/QEMU + libvirt |
| VM name | `blackarch` |
| OS | Arch Linux (x86_64) + BlackArch repo |
| Desktop | XFCE4 |
| CPU | 6 vCPUs |
| RAM | 12 GB |
| Disk | 80 GB qcow2 on the external SSD (`/mnt/essd/libvirt/`) |
| Network | libvirt `default` NAT network |
| Console | Cockpit → Virtual machines → `blackarch` → Console |

> 12 GB is a lot on a 32 GB box that also runs Immich and GitLab. Shut the VM down when you're not using it.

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

## 1. Install KVM and libvirt on the host

```sh
sudo dnf group install -y virtualization
sudo dnf install -y cockpit-machines
sudo systemctl enable --now libvirtd
```

Check that the CPU supports it (Xeon E5-2690 has VT-x, it should print a number above 0):

```sh
grep -cE 'vmx|svm' /proc/cpuinfo
```

## 2. Put the VM disks on the external SSD (with the right SELinux label)

The OS SSD only has 110 GB, so VM disks go to `/mnt/essd`:

```sh
sudo mkdir -p /mnt/essd/libvirt
sudo semanage fcontext -a -t virt_image_t "/mnt/essd/libvirt(/.*)?"
sudo restorecon -Rv /mnt/essd/libvirt
```

## 3. Download the Arch ISO

Get the latest ISO from [archlinux.org/download](https://archlinux.org/download/) into the same folder:

```sh
cd /mnt/essd/libvirt
sudo curl -LO https://geo.mirror.pkgbuild.com/iso/latest/archlinux-x86_64.iso
sudo restorecon -Rv /mnt/essd/libvirt
```

## 4. Create the VM

```sh
sudo virt-install --name blackarch --memory 12288 --vcpus 6 --cpu host-passthrough --os-variant archlinux --disk path=/mnt/essd/libvirt/blackarch.qcow2,size=80,format=qcow2,bus=virtio --cdrom /mnt/essd/libvirt/archlinux-x86_64.iso --network network=default,model=virtio --graphics spice --boot uefi --noautoconsole
```

Open the console from Cockpit (`https://192.168.8.7:9090` → **Virtual machines** → `blackarch` → **Console**) and install Arch as usual (`archinstall` works fine), with XFCE4 as the desktop.

## 5. Add the BlackArch repo (inside the VM)

```sh
curl -O https://blackarch.org/strap.sh
sha1sum strap.sh    # compare with the checksum on blackarch.org/downloads
chmod +x strap.sh
sudo ./strap.sh
sudo pacman -Syu
```

---

## User setup (inside the VM, as root)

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
sudo pacman -S btop
btop
```

---

## Managing the VM (on the Fedora host)

```sh
# list VMs
sudo virsh list --all

# start / clean shutdown / force off
sudo virsh start blackarch
sudo virsh shutdown blackarch
sudo virsh destroy blackarch

# start it at boot (off by default, it's a big VM)
sudo virsh autostart blackarch
sudo virsh autostart --disable blackarch
```

---

## Backup

Shut it down, then copy the disk:

```sh
sudo virsh shutdown blackarch
sudo mkdir -p /mnt/hdd1/backups
sudo cp --sparse=always /mnt/essd/libvirt/blackarch.qcow2 /mnt/hdd1/backups/
sudo virsh dumpxml blackarch | sudo tee /mnt/hdd1/backups/blackarch.xml
```

Or take a snapshot before a risky change:

```sh
sudo virsh snapshot-create-as blackarch before-update
```

---

## Useful commands (inside the VM)

```sh
# update everything !
sudo pacman -Syu

# search BlackArch packages
pacman -Ss <tool_name>

# list BlackArch tool groups
pacman -Sg | grep blackarch
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `Permission denied` on the qcow2 or ISO | SELinux label. Redo step 2 (`semanage` + `restorecon`) |
| VM is very slow | `--cpu host-passthrough` missing, or KVM not loaded: `lsmod \| grep kvm` |
| `network 'default' is not active` | `sudo virsh net-start default` then `sudo virsh net-autostart default` |
| No Virtual machines page in Cockpit | `sudo dnf install -y cockpit-machines`, then reload the page |

---

## References

- [BlackArch Linux](https://blackarch.org/)
- [Fedora: getting started with virtualization](https://docs.fedoraproject.org/en-US/quick-docs/virtualization-getting-started/)
- [virt-install](https://github.com/virt-manager/virt-manager/blob/main/man/virt-install.rst)
- [Cockpit Machines](https://cockpit-project.org/guide/latest/feature-virtualmachines)
- [Arch Wiki: pacman](https://wiki.archlinux.org/title/Pacman)
