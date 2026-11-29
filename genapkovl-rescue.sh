#!/bin/sh
set -eu

host=$1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/etc/profile.d" "$tmp/etc/apk" "$tmp/etc/network" "$tmp/usr/local/sbin"
if [ -d /keys ]; then
    for key in /keys/*; do
        [ -e "$key" ] || continue
        case "$key" in
            /keys/README.md) continue ;;
            /keys/*.pub) ;;
            *) echo "Unerwartete Datei in keys/: ${key##*/}" >&2; exit 1 ;;
        esac
        [ -f "$key" ] || { echo "Kein regulaerer Public Key: $key" >&2; exit 1; }
        awk -v source="$key" '
            /^#/ || NF == 0 { next }
            $1 !~ /^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521))$/ ||
            $2 !~ /^[A-Za-z0-9+\/=]+$/ {
                print "Ungueltiger SSH-Public-Key in " source ":" NR > "/dev/stderr"
                exit 1
            }
            { print; found = 1 }
            END { if (!found) { print "Kein SSH-Public-Key in " source > "/dev/stderr"; exit 1 } }
        ' "$key" >> "$tmp/authorized_keys"
    done
fi
if [ -s "$tmp/authorized_keys" ]; then
    mkdir -p "$tmp/root/.ssh"
    chmod 700 "$tmp/root/.ssh"
    mv "$tmp/authorized_keys" "$tmp/root/.ssh/authorized_keys"
    chmod 600 "$tmp/root/.ssh/authorized_keys"
fi
cp /aports/scripts/rescue-net.sh "$tmp/usr/local/sbin/rescue-net"
chmod 755 "$tmp/usr/local/sbin/rescue-net"
cp /aports/scripts/rescue-ssh.sh "$tmp/usr/local/sbin/rescue-ssh"
chmod 755 "$tmp/usr/local/sbin/rescue-ssh"
cp /aports/scripts/rescue-boot.sh "$tmp/usr/local/sbin/rescue-boot"
chmod 755 "$tmp/usr/local/sbin/rescue-boot"
printf '%s\n' "$host" > "$tmp/etc/hostname"
printf 'auto lo\niface lo inet loopback\n' > "$tmp/etc/network/interfaces"
cat > "$tmp/etc/apk/world" <<'EOF'
alpine-base
busybox
openssl
dropbear
mdadm
lvm2
cryptsetup
e2fsprogs
xfsprogs
btrfs-progs
dosfstools
exfatprogs
lsblk
pciutils
kmod
iproute2-minimal
EOF

rc_add() {
    mkdir -p "$tmp/etc/runlevels/$2"
    ln -s "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}
for service in devfs dmesg mdev hwdrivers modloop; do rc_add "$service" sysinit; done
for service in hwclock modules sysctl hostname bootmisc syslog; do rc_add "$service" boot; done
for service in mount-ro killprocs savecache; do rc_add "$service" shutdown; done
mkdir -p "$tmp/etc/init.d"
cat > "$tmp/etc/init.d/rescue-auto" <<'EOF'
#!/sbin/openrc-run
description="Start rescue SSH and background DHCP"
depend() { after bootmisc; }
start() {
    ebegin "Starting rescue access"
    /usr/local/sbin/rescue-boot start
    eend $?
}
EOF
chmod 755 "$tmp/etc/init.d/rescue-auto"
rc_add rescue-auto default

cat > "$tmp/etc/profile.d/rescue.sh" <<'EOF'
rescue-fw() {
    if [ -L /lib/firmware ]; then
        mkdir -p /run/rescue-firmware
        cp -a /lib/firmware/. /run/rescue-firmware/ || return
        rm /lib/firmware || return
        ln -s /run/rescue-firmware /lib/firmware || return
    fi
    apk add "$@"
}
EOF
mkdir -p "$tmp/root"
tar -c -C "$tmp" etc usr root | gzip -9n > "$host.apkovl.tar.gz"
