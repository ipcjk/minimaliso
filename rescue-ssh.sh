#!/bin/sh
set -eu

if pidof dropbear >/dev/null 2>&1; then
    echo 'SSH läuft bereits.'
    exit 0
fi

echo 'Root-Passwort für diese Live-Sitzung setzen:'
passwd root
mkdir -p /etc/dropbear
dropbear -R -E -p 22

echo 'SSH läuft auf Port 22. Verbindung: ssh root@SERVER-IP'
ip -4 -o addr show scope global
