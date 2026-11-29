#!/bin/sh
set -eu

modloop=$1
kver=$2
module_dir="$modloop/modules/$kver"
kernel_dir="$module_dir/kernel"
all=$(mktemp)
initial=$(mktemp)
keep=$(mktemp)
trap 'rm -f "$all" "$initial" "$keep"' EXIT

find "$kernel_dir" -type f -name '*.ko' | while IFS= read -r module; do
    relative=${module#"$module_dir"/}
    printf '%s\n' "$relative"
done | sort -u > "$all"

while IFS= read -r relative; do
    case "$relative" in
        kernel/crypto/*|kernel/lib/*|kernel/fs/*|\
        kernel/net/ipv4/*|kernel/net/ipv6/*|kernel/net/core/*|kernel/net/packet/*|\
        kernel/drivers/ata/*|kernel/drivers/scsi/*|kernel/drivers/nvme/*|\
        kernel/drivers/md/*|kernel/drivers/block/*|kernel/drivers/virtio/*|\
        kernel/drivers/usb/storage/*|kernel/drivers/usb/host/*|\
        kernel/drivers/usb/core/*|kernel/drivers/net/virtio_net.ko|\
        kernel/drivers/net/ethernet/intel/*|\
        kernel/drivers/net/ethernet/realtek/*|\
        kernel/drivers/net/ethernet/broadcom/*|\
        kernel/drivers/net/ethernet/mellanox/*|\
        kernel/drivers/net/ethernet/amazon/*|\
        kernel/drivers/net/ethernet/google/*)
            printf '%s\n' "$relative" ;;
    esac
done < "$all" > "$initial"

awk '
    NR == FNR { keep[$0] = 1; next }
    {
        colon = index($0, ":")
        if (colon) {
            module = substr($0, 1, colon - 1)
            deps[module] = substr($0, colon + 1)
        }
    }
    END {
        do {
            changed = 0
            for (module in keep) {
                count = split(deps[module], names, /[[:space:]]+/)
                for (i = 1; i <= count; i++) {
                    if (names[i] != "" && !(names[i] in keep)) {
                        keep[names[i]] = 1
                        changed = 1
                    }
                }
            }
        } while (changed)
        for (module in keep) print module
    }
' "$initial" "$module_dir/modules.dep" | sort -u > "$keep"

comm -23 "$all" "$keep" | while IFS= read -r relative; do
    rm "$module_dir/$relative"
done

mkdir "$modloop/lib"
ln -s ../modules "$modloop/lib/modules"
depmod -b "$modloop" "$kver"
rm "$modloop/lib/modules"
rmdir "$modloop/lib"
