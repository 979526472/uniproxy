# Device profile: tplink (TP-LINK routers / br-lan)
# Manages boot autostart only; install directory ($DIR) is determined by uniproxy.sh.

INIT_SCRIPT="${UNIPROXY_INIT_SCRIPT:-/etc/init.d/uniproxy}"
LAN_IF="${UNIPROXY_LAN_IF:-br-lan}"

device_autostart_enable() {
    [ -d /etc/init.d ] || {
        echo "[error] /etc/init.d not found; this device profile expects an OpenWrt-like init system" >&2
        return 1
    }
    cat > "$INIT_SCRIPT" <<EOF
#!/bin/sh /etc/rc.common

START=99
STOP=10

start() {
    (
        for i in \$(seq 1 90); do
            ip -4 addr show dev "$LAN_IF" 2>/dev/null | grep -q "inet " && break
            sleep 1
        done
        # Avoid the Wi-Fi/5G CAC initialization window on TP-LINK firmware.
        sleep 20
        [ -f /var/run/uniproxy.stop ] && exit 0
        [ -x "$DIR/uniproxy.sh" ] && "$DIR/uniproxy.sh" start
    ) &
}

stop() {
    [ -x "$DIR/uniproxy.sh" ] && "$DIR/uniproxy.sh" stop
}

restart() {
    [ -x "$DIR/uniproxy.sh" ] && "$DIR/uniproxy.sh" restart
}
EOF
    chmod +x "$INIT_SCRIPT"
    if ! "$INIT_SCRIPT" enable >/dev/null 2>&1; then
        mkdir -p /etc/rc.d
        ln -sf ../init.d/uniproxy /etc/rc.d/S99uniproxy
    fi
    echo "uniproxy autostart enabled via $INIT_SCRIPT"
}

device_autostart_disable() {
    _changed=0
    if [ -f "$INIT_SCRIPT" ]; then
        [ -x "$INIT_SCRIPT" ] && "$INIT_SCRIPT" disable >/dev/null 2>&1 || true
        rm -f "$INIT_SCRIPT"
        echo "uniproxy autostart removed ($INIT_SCRIPT)"
        _changed=1
    fi
    for link in /etc/rc.d/S*uniproxy; do
        [ -e "$link" ] || continue
        rm -f "$link"
        echo "uniproxy autostart link removed ($link)"
        _changed=1
    done
    if [ "$_changed" -eq 0 ]; then
        echo "uniproxy autostart is not enabled"
    fi
}

device_autostart_status() {
    if [ -x "$INIT_SCRIPT" ]; then
        if ls /etc/rc.d/S*uniproxy >/dev/null 2>&1; then
            echo "autostart: enabled ($INIT_SCRIPT)"
        else
            echo "autostart: disabled ($INIT_SCRIPT exists but not enabled)"
        fi
        return 0
    fi
    echo "autostart: disabled"
}
