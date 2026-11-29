#!/bin/sh
set -eu

choose_interface() {
    count=0
    printf 'Netzwerkkarten:\n'
    for path in /sys/class/net/*; do
        iface=${path##*/}
        [ "$iface" = lo ] && continue
        count=$((count + 1))
        mac=$(cat "$path/address")
        driver=unbekannt
        if [ -e "$path/device/driver" ]; then
            driver=$(basename "$(readlink -f "$path/device/driver")")
        fi
        printf '  %s) %s  %s  %s\n' "$count" "$iface" "$mac" "$driver"
    done
    [ "$count" -gt 0 ] || { echo 'Keine Netzwerkkarte gefunden.' >&2; exit 1; }

    printf 'Nummer wählen: '
    IFS= read -r choice
    count=0
    for path in /sys/class/net/*; do
        iface=${path##*/}
        [ "$iface" = lo ] && continue
        count=$((count + 1))
        if [ "$choice" = "$count" ]; then
            selected_iface=$iface
            return
        fi
    done
    echo 'Ungültige Auswahl.' >&2
    exit 1
}

if [ "$#" -gt 1 ]; then
    echo 'Aufruf: rescue-net [netzwerkkarte]' >&2
    exit 2
fi

if [ "$#" -eq 1 ]; then
    selected_iface=$1
    mode=dhcp
else
    choose_interface
    printf 'Konfiguration: 1) DHCP  2) Feste IPv4-Adresse [1/2]: '
    IFS= read -r choice
    case "$choice" in
        1|d|D) mode=dhcp ;;
        2|s|S) mode=static ;;
        *) echo 'Ungültige Auswahl.' >&2; exit 1 ;;
    esac
fi

[ -d "/sys/class/net/$selected_iface" ] || {
    echo "Netzwerkkarte $selected_iface nicht gefunden." >&2
    exit 1
}

ip link set "$selected_iface" up

if [ "$mode" = dhcp ]; then
    udhcpc -i "$selected_iface" -n -q
else
    printf 'IPv4-Adresse mit Präfix (z. B. 192.168.1.20/24): '
    IFS= read -r address
    case "$address" in */*) ;; *) echo 'Bitte Adresse mit /Präfix eingeben.' >&2; exit 1 ;; esac
    printf 'Gateway: '
    IFS= read -r gateway
    [ -n "$gateway" ] || { echo 'Gateway fehlt.' >&2; exit 1; }
    printf 'DNS-Server (einer oder mehrere, durch Leerzeichen getrennt): '
    IFS= read -r dns_servers
    [ -n "$dns_servers" ] || { echo 'DNS-Server fehlt.' >&2; exit 1; }

    ip -4 addr flush dev "$selected_iface"
    ip -4 addr add "$address" dev "$selected_iface"
    ip -4 route replace default via "$gateway" dev "$selected_iface"
    : > /etc/resolv.conf
    for server in $dns_servers; do
        printf 'nameserver %s\n' "$server" >> /etc/resolv.conf
    done
fi

for repo in main community; do
    url="https://dl-cdn.alpinelinux.org/alpine/v3.22/$repo"
    grep -qxF "$url" /etc/apk/repositories || printf '%s\n' "$url" >> /etc/apk/repositories
done
/usr/local/sbin/rescue-boot refresh 2>/dev/null || true

printf '\nNetzwerk eingerichtet:\n'
ip -4 addr show dev "$selected_iface"
ip -4 route show default
cat /etc/resolv.conf
printf '\nFür zusätzliche Pakete: apk update && apk add PAKET\n'
