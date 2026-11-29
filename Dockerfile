FROM alpine:3.22

RUN apk add --no-cache \
    abuild alpine-conf apk-tools bash busybox coreutils doas dosfstools fakeroot \
    git grub mtools squashfs-tools syslinux xorriso

RUN git clone --depth 1 --branch 3.22-stable \
    https://gitlab.alpinelinux.org/alpine/aports.git /aports
COPY trim-kernel-metadata.patch /tmp/trim-kernel-metadata.patch
RUN cd /aports/scripts && patch -p1 < /tmp/trim-kernel-metadata.patch

# The upstream ISO profile pulls the entire firmware collection. For a compact
# rescue image keep the kernel modules, but use Alpine's empty firmware provider.
RUN grep -q 'linux-$_f linux-firmware wireless-regdb' /aports/scripts/mkimg.base.sh && \
    sed -i 's/linux-$_f linux-firmware wireless-regdb/linux-$_f linux-firmware-none/' \
    /aports/scripts/mkimg.base.sh
RUN grep -q 'PACKAGES="$PACKAGES linux-$FLAVOR linux-firmware"' /usr/sbin/update-kernel && \
    sed -i 's/PACKAGES="$PACKAGES linux-$FLAVOR linux-firmware"/PACKAGES="$PACKAGES linux-$FLAVOR linux-firmware-none"/' \
    /usr/sbin/update-kernel
RUN grep -q 'if \[ -e "$ROOTFS"/lib/modules/\*/kernel/drivers/bluetooth/btbcm.ko\* \]; then' /usr/sbin/update-kernel && \
    sed -i 's@if \[ -e "$ROOTFS"/lib/modules/\*/kernel/drivers/bluetooth/btbcm.ko\* \]; then@if [ -d "$ROOTFS"/lib/firmware/brcm ] \&\& [ -e "$ROOTFS"/lib/modules/*/kernel/drivers/bluetooth/btbcm.ko* ]; then@' \
    /usr/sbin/update-kernel

COPY mkimg.rescue.sh /aports/scripts/mkimg.rescue.sh
COPY genapkovl-rescue.sh /aports/scripts/genapkovl-rescue.sh
COPY rescue-net.sh /aports/scripts/rescue-net.sh
COPY rescue-ssh.sh /aports/scripts/rescue-ssh.sh
COPY rescue-boot.sh /aports/scripts/rescue-boot.sh
RUN chmod +x /aports/scripts/genapkovl-rescue.sh
COPY prune-modules.sh /prune-modules.sh
RUN grep -q '^mksquashfs \$MODLOOP ' /usr/sbin/update-kernel && \
    sed -i '/^mksquashfs \$MODLOOP /i sh /prune-modules.sh "$MODLOOP" "$KVER"' \
    /usr/sbin/update-kernel
COPY build.sh /build.sh
RUN chmod +x /build.sh

WORKDIR /aports/scripts
ENTRYPOINT ["/build.sh"]
