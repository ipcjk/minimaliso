profile_rescue() {
    profile_standard
    title="Rescue"
    desc="Offline rescue shell with mdadm and storage tools"
    profile_abbrev="resc"
    arch="x86_64"
    kernel_flavors="lts"
    kernel_addons=""
    modloop_addons="linux-firmware-adaptec linux-firmware-bnx2 \
        linux-firmware-bnx2x linux-firmware-qlogic"
    kernel_cmdline="console=tty0 console=ttyS0,115200"
    syslinux_serial="0 115200"
    hostname="rescue"
    apkovl="genapkovl-rescue.sh"
    apks="alpine-base busybox openssl dropbear mdadm lvm2 cryptsetup e2fsprogs xfsprogs \
        btrfs-progs dosfstools exfatprogs lsblk pciutils kmod iproute2-minimal \
        linux-firmware-adaptec linux-firmware-bnx2 linux-firmware-bnx2x \
        linux-firmware-qlogic"
}
