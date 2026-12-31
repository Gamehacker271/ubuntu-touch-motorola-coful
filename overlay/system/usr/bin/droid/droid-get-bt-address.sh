#!/bin/sh
# Populate Bluetooth MAC address from Motorola's ro.boot.btmacaddr property.
# Invoked automatically by /usr/bin/droid/bluebinder_post.sh.
bt_mac="$(/usr/bin/getprop ro.boot.btmacaddr 2>/dev/null | tr '[:lower:]' '[:upper:]')"
if [ -n "$bt_mac" ]; then
    mkdir -p /var/lib/bluetooth
    printf '%s\n' "$bt_mac" > /var/lib/bluetooth/board-address
    chown root:root /var/lib/bluetooth/board-address
    chmod 644 /var/lib/bluetooth/board-address
fi
exit 0
