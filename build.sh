#!/bin/sh
set -eu

mkdir -p /out /tmp/rescue-build
export PACKAGER="Rescue ISO Builder <rescue@example.invalid>"
abuild-keygen -an
cp /root/.abuild/*.rsa.pub /etc/apk/keys/

cd /aports/scripts
./mkimage.sh \
    --tag v3.22 \
    --outdir /out \
    --workdir /tmp/rescue-build \
    --arch x86_64 \
    --repository https://dl-cdn.alpinelinux.org/alpine/v3.22/main \
    --extra-repository https://dl-cdn.alpinelinux.org/alpine/v3.22/community \
    --profile rescue

for iso in /out/*.iso; do
    [ -f "$iso" ] || { echo 'Keine ISO erzeugt' >&2; exit 1; }
    (cd /out && sha256sum "$(basename "$iso")") > "$iso.sha256"
    ls -lh "$iso"
done
