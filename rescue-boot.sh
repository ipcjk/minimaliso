#!/bin/sh
set -eu

state=/run/rescue
password_alphabet='ABCDEFGHJKMNPQRSTUVWX23456789'

new_password() {
    while :; do
        password=$(openssl rand -base64 96 | tr -dc "$password_alphabet" | head -c 8)
        [ "${#password}" -eq 8 ] && { printf '%s\n' "$password"; return; }
    done
}

show_banner() {
    password=$(cat "$state/password")
    addresses=$(ip -o addr show scope global | awk '{print "  " $2 "  " $4}')
    {
        printf 'Rescue-ISO  |  SSH: root auf Port 22\n'
        printf 'SSH-/Root-Passwort: %s\n' "$password"
        printf 'IP-Adressen:\n'
        if [ -n "$addresses" ]; then
            printf '%s\n' "$addresses"
        else
            printf '  noch keine (DHCP läuft im Hintergrund)\n'
        fi
        printf 'Statische Adresse: nach Login rescue-net starten\n\n'
    } > /etc/issue
}

case "${1:-start}" in
    refresh)
        [ -f "$state/password" ] && show_banner
        exit 0
        ;;
    dhcp)
        for path in /sys/class/net/*; do
            iface=${path##*/}
            [ "$iface" = lo ] && continue
            (
                ip link set "$iface" up
                udhcpc -i "$iface" -n -q -t 2 -T 1
            ) > "$state/dhcp-$iface.log" 2>&1 &
        done
        wait || true
        show_banner
        { printf '\n'; cat /etc/issue; } > /dev/console
        exit 0
        ;;
    start)
        mkdir -p "$state" /etc/dropbear
        chmod 700 "$state"
        new_password > "$state/password"
        chmod 600 "$state/password"
        printf 'root:%s\n' "$(cat "$state/password")" | chpasswd
        show_banner
        dropbear -R -E -p 22
        /usr/local/sbin/rescue-boot dhcp > "$state/dhcp.log" 2>&1 &
        exit 0
        ;;
    *)
        echo 'Aufruf: rescue-boot [start|dhcp|refresh]' >&2
        exit 2
        ;;
esac
