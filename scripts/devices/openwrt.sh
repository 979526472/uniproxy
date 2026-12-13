# Device profile: openwrt (Generic OpenWrt devices)
# Manages boot autostart only; install directory ($DIR) is determined by uniproxy.sh.

INIT_SCRIPT="${UNIPROXY_INIT_SCRIPT:-/etc/init.d/uniproxy}"
RC_LOCAL="${UNIPROXY_RC_LOCAL:-/etc/rc.local}"

device_autostart_enable() {
    if [ -d /etc/init.d ] && [ -f /etc/rc.common ]; then
        cat > "$INIT_SCRIPT" <<EOF
#!/bin/sh /etc/rc.common

START=99
STOP=10

start() {
    "$DIR/uniproxy.sh" start
}

stop() {
    "$DIR/uniproxy.sh" stop
}

restart() {
    "$DIR/uniproxy.sh" restart
}
EOF
        chmod +x "$INIT_SCRIPT"
        "$INIT_SCRIPT" enable
        echo "uniproxy autostart enabled via $INIT_SCRIPT"
        return 0
    fi

    if [ -f "$RC_LOCAL" ]; then
        HOOK_LINE="\"$DIR/uniproxy.sh\" start # uniproxy-autostart"
        _rc=0
        grep -v "uniproxy-autostart" "$RC_LOCAL" > "${RC_LOCAL}.clean" || _rc=$?
        if [ "$_rc" -gt 1 ]; then
            rm -f "${RC_LOCAL}.clean"
            echo "[error] failed to read $RC_LOCAL" >&2
            return 1
        fi
        if grep -q "^exit 0" "${RC_LOCAL}.clean" 2>/dev/null; then
            awk -v line="$HOOK_LINE" '!done && /^exit 0/ { print line; done=1 } { print }' "${RC_LOCAL}.clean" > "${RC_LOCAL}.tmp"
        else
            cat "${RC_LOCAL}.clean" > "${RC_LOCAL}.tmp"
            printf '%s\n' "$HOOK_LINE" >> "${RC_LOCAL}.tmp"
        fi
        rm -f "${RC_LOCAL}.clean"
        if grep -q "uniproxy-autostart" "${RC_LOCAL}.tmp" && mv "${RC_LOCAL}.tmp" "$RC_LOCAL"; then
            chmod +x "$RC_LOCAL"
            echo "uniproxy autostart enabled in $RC_LOCAL"
            return 0
        fi
        rm -f "${RC_LOCAL}.tmp"
        echo "[error] failed to update $RC_LOCAL" >&2
        return 1
    fi

    echo "[error] neither /etc/rc.common nor $RC_LOCAL found" >&2
    return 1
}

device_autostart_disable() {
    _changed=0

    if [ -f "$INIT_SCRIPT" ]; then
        [ -x "$INIT_SCRIPT" ] && "$INIT_SCRIPT" disable >/dev/null 2>&1 || true
        rm -f "$INIT_SCRIPT"
        echo "uniproxy autostart removed ($INIT_SCRIPT)"
        _changed=1
    fi

    if [ -f "$RC_LOCAL" ] && grep -q "uniproxy-autostart" "$RC_LOCAL" 2>/dev/null; then
        _rc=0
        grep -v "uniproxy-autostart" "$RC_LOCAL" > "${RC_LOCAL}.tmp" || _rc=$?
        if [ "$_rc" -gt 1 ]; then
            rm -f "${RC_LOCAL}.tmp"
            echo "[error] failed to update $RC_LOCAL" >&2
            return 1
        fi
        mv "${RC_LOCAL}.tmp" "$RC_LOCAL" && chmod +x "$RC_LOCAL"
        echo "uniproxy autostart removed from $RC_LOCAL"
        _changed=1
    fi

    if [ "$_changed" -eq 0 ]; then
        echo "uniproxy autostart is not enabled"
    fi
}

device_autostart_status() {
    if [ -x "$INIT_SCRIPT" ]; then
        if ls /etc/rc.d/S*uniproxy >/dev/null 2>&1; then
            echo "autostart: enabled ($INIT_SCRIPT)"
            return 0
        fi
        echo "autostart: disabled ($INIT_SCRIPT exists but not enabled)"
        return 0
    fi
    if [ -f "$RC_LOCAL" ] && grep -q "uniproxy-autostart" "$RC_LOCAL" 2>/dev/null; then
        echo "autostart: enabled ($RC_LOCAL)"
        return 0
    fi
    echo "autostart: disabled"
}
