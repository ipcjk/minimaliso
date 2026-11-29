# Small rescue ISO for KVM and bare metal

[Deutsche Dokumentation](README.md)

This project builds an Alpine-based x86_64 ISO that boots with BIOS or UEFI. It
includes BusyBox, `ip`, `mdadm`, LVM, LUKS, ext4, XFS, Btrfs, FAT/VFAT, and
exFAT. The `linux-lts` kernel uses a selectively reduced module image while
retaining storage, RAID, NVMe, and common network drivers. The full firmware
collection is omitted. Small firmware packages for Adaptec, Broadcom
bnx2/bnx2x, and QLogic are available offline on the ISO. Other controllers may
need firmware that is not included. The current ISO is about 73 MiB.

Dropbear starts automatically at boot. Each live session gets a new root
password consisting of exactly eight uppercase letters and digits. Y/Z,
easily confused characters (I/L/O/0/1), and special characters are excluded.
The password appears on the console before login. DHCP runs in the background
on detected network interfaces, so the login shell does not wait for a DHCP
reply. When DHCP finishes, the IP addresses and password are shown again on
the console. If DHCP is unavailable, use `rescue-net` to set a static address.

You can optionally place SSH public keys in `keys/*.pub`. The build adds them
to `/root/.ssh/authorized_keys`. Keep private keys on your own machine. Git
ignores personal files in `keys/` and generated ISOs in `dist/`.

## ISO size breakdown

| Component | Size | Purpose |
| --- | ---: | --- |
| Kernel modules and selected firmware (`modloop`) | 24.6 MiB | RAID, SAS, SATA, NVMe, networking, filesystems |
| Boot environment (`initramfs`) | 18.7 MiB | Loads the live system at boot |
| Offline packages | 13.4 MiB | `mdadm`, LVM, filesystem and network tools |
| Linux kernel | 13.1 MiB | The kernel itself |
| BIOS/UEFI boot files | 2.5 MiB | Syslinux and GRUB |
| ISO structure and padding | about 0.7 MiB | Filesystem overhead and padding |
| **Total** | **about 73 MiB** | |

`System.map` and the kernel configuration were removed because the rescue boot
does not need them. The offline APK files are already compressed. An additional
xz SquashFS test saved only about 0.15 MiB.

## Build

On a **Linux x86_64 machine** with Docker:

```sh
docker build --platform linux/amd64 -t rescue-iso .
mkdir -p dist
docker run --rm --privileged --platform linux/amd64 \
  -v "$PWD/dist:/out" -v "$PWD/keys:/keys:ro" rescue-iso
```

The ISO is written to `dist/`. Alpine's build tools and ISO filesystem
creation require `--privileged`. The build downloads packages from the
official Alpine repositories; the finished ISO can be used offline.

## Verify

```sh
file dist/*.iso
du -h dist/*.iso
qemu-system-x86_64 -m 1024 -cdrom dist/*.iso -boot d
```

For UEFI, also test with OVMF. Once the live system has booted:

```sh
cat /proc/mdstat
mdadm --version
modinfo aacraid
modinfo megaraid_sas
modprobe -v 3w-9xxx
modinfo nvme
lsblk -f
ip addr
modinfo vfat
modinfo exfat
fsck.vfat -V
fsck.exfat -V

# Configure networking interactively (select an interface, DHCP or static IPv4):
rescue-net
apk update
apk add <package>

# If you know the interface name, DHCP can be requested directly:
rescue-net eth0

# SSH is already running; the password and IP addresses appear on the console.

# If additional firmware is needed:
rescue-fw linux-firmware-<vendor>
modprobe <driver-module>
```

Actual controller support depends on the kernel version, available modules,
and any required firmware. The modules listed above were loaded in QEMU tests.
Before installing a package, `rescue-fw` makes the firmware directory writable
in RAM. Downloads require working DNS and internet access. The bundled
firmware packages can also be installed offline with `rescue-fw`.

## Typical rescue workflow

```sh
lsblk -f
mdadm --examine --scan
mdadm --assemble --scan
cat /proc/mdstat
vgchange -ay                 # if LVM is used
mount -o ro /dev/mapper/NAME /mnt
mount --rbind /dev /mnt/dev
mount --rbind /proc /mnt/proc
mount --rbind /sys /mnt/sys
chroot /mnt /bin/sh
```

These examples initially mount the target read-only. Check the RAID state,
device names, and filesystems before making changes.
