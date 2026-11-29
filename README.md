# Kleine Rescue-ISO für KVM und Bare Metal

[English documentation](README.en.md)

Dieses Projekt baut eine Alpine-basierte x86_64-ISO mit BIOS- und UEFI-Start,
BusyBox, `ip`, `mdadm`, LVM, LUKS, ext4, XFS, Btrfs, FAT/VFAT und exFAT. Der `linux-lts`
Kernel wird mit einem gezielt verkleinerten Modulabbild verwendet. Storage-,
RAID-, NVMe- und wichtige Netzwerktreiber bleiben enthalten. Die große allgemeine
Firmware-Sammlung ist nicht enthalten. Kleine Firmwarepakete für Adaptec,
Broadcom bnx2/bnx2x und QLogic liegen offline auf der ISO. Andere Controller
mit extern benötigter Firmware können deshalb fehlen. Der aktuelle Build ist
rund 73 MiB groß.

Dropbear startet beim Booten automatisch. Für jede Live-Sitzung wird ein neues
Root-Passwort aus genau acht Großbuchstaben und Ziffern erzeugt. Y/Z, leicht
verwechselbare Zeichen (I/L/O/0/1) und Sonderzeichen werden nicht verwendet.
Das Passwort wird vor dem Login auf der Konsole angezeigt. DHCP läuft
für die gefundenen Netzwerkkarten im Hintergrund, damit die Login-Shell nicht
auf eine DHCP-Antwort wartet. Sobald DHCP fertig ist, erscheinen die IP-Adressen
und das Passwort erneut auf der Konsole. Ohne DHCP kann `rescue-net` eine
statische Adresse setzen.

Optional können öffentliche SSH-Schlüssel als `keys/*.pub` hinterlegt werden.
Der Build übernimmt sie in `/root/.ssh/authorized_keys`. Private Schlüssel
bleiben auf dem eigenen Rechner. Die eigenen Dateien in `keys/` und die fertige
ISO in `dist/` werden von Git ignoriert.

## Platzbedarf der ISO

| Bestandteil | Größe | Zweck |
| --- | ---: | --- |
| Kernelmodule und ausgewählte Firmware (`modloop`) | 24,6 MiB | RAID, SAS, SATA, NVMe, Netzwerk, Dateisysteme |
| Startsystem (`initramfs`) | 18,7 MiB | Live-System beim Booten laden |
| Offline-Pakete | 13,4 MiB | `mdadm`, LVM, Dateisystem- und Netzwerkwerkzeuge |
| Linux-Kernel | 13,1 MiB | Kernel selbst |
| BIOS-/UEFI-Bootdateien | 2,5 MiB | Syslinux und GRUB |
| ISO-Struktur und Rundung | ca. 0,7 MiB | Dateisystem und Padding |
| **Gesamt** | **rund 73 MiB** | |

`System.map` und die Kernelkonfiguration wurden entfernt; beide werden für den
Rescue-Boot nicht benötigt. Die Offline-Pakete sind bereits komprimierte APK-Dateien.
Ein zusätzlicher xz-SquashFS-Test reduzierte sie nur um etwa 0,15 MiB.

## Bauen

Auf einem **Linux-x86_64-Rechner** mit Docker:

```sh
docker build --platform linux/amd64 -t rescue-iso .
mkdir -p dist
docker run --rm --privileged --platform linux/amd64 \
  -v "$PWD/dist:/out" -v "$PWD/keys:/keys:ro" rescue-iso
```

Das Ergebnis liegt in `dist/`. `--privileged` wird für die Alpine-Buildwerkzeuge
und das Erzeugen des ISO-Dateisystems benötigt. Der Build lädt Pakete aus den
offiziellen Alpine-Repositories; die fertige ISO ist offline nutzbar.

## Prüfen

```sh
file dist/*.iso
du -h dist/*.iso
qemu-system-x86_64 -m 1024 -cdrom dist/*.iso -boot d
```

Für UEFI zusätzlich mit OVMF testen. Im gestarteten System:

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

# Netzwerk interaktiv einrichten (Karte wählen, DHCP oder feste IPv4):
rescue-net
apk update
apk add <paketname>

# Falls eth0 bekannt ist, geht DHCP auch direkt:
rescue-net eth0

# SSH läuft bereits; Passwort und IP-Adressen stehen auf der Konsole.

# Falls ein zusätzliches Firmwarepaket gebraucht wird:
rescue-fw linux-firmware-<hersteller>
modprobe <treibermodul>
```

Welche Controller tatsächlich unterstützt werden, hängt von der Kernel-Version,
den vorhandenen Modulen und eventuell benötigter Firmware ab. Die oben genannten
Module wurden im QEMU-Test geladen. `rescue-fw`
stellt vor der Paketinstallation ein beschreibbares Firmware-Verzeichnis im RAM
bereit. Downloads erfordern funktionierende DNS- und Internetverbindung.
Die mitgelieferten Firmwarepakete lassen sich auch ohne Internet mit
`rescue-fw` installieren.

## Typischer Rettungsablauf

```sh
lsblk -f
mdadm --examine --scan
mdadm --assemble --scan
cat /proc/mdstat
vgchange -ay                 # falls LVM verwendet wird
mount -o ro /dev/mapper/NAME /mnt
mount --rbind /dev /mnt/dev
mount --rbind /proc /mnt/proc
mount --rbind /sys /mnt/sys
chroot /mnt /bin/sh
```

Die Beispiele mounten zunächst nur lesend. Vor Schreibzugriffen RAID-Zustand,
Gerätenamen und Dateisystem prüfen.
