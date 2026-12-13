# Device profile: generic_linux (Generic Linux: Debian / Ubuntu / CentOS / Arch / Alpine, etc.)
# Manages boot autostart only; install directory ($DIR) is determined by uniproxy.sh.

SYSTEMD_UNIT="${UNIPROXY_SYSTEMD_UNIT:-/etc/systemd/system/uniproxy.service}"
RC_LOCAL="${UNIPROXY_RC_LOCAL:-/etc/rc.local}"

device_autostart_enable() {
    HOOK_LINE="\"$DIR/uniproxy.sh\" start # uniproxy-autostart"

    if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
        cat > "$SYSTEMD_UNIT" <<EOF
[Unit]
Description=UniProxy Transparent Proxy Service
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=$DIR/uniproxy.sh start
ExecStop=$DIR/uniproxy.sh stop

[Install]
WantedBy=multi-user.target
EOF
        systemctl daemon-reload
        systemctl enable uniproxy.service
        echo "uniproxy autostart enabled via systemd ($SYSTEMD_UNIT)"
        return 0
    fi

    if [ -f "$RC_LOCAL" ]; then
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

    if command -v crontab >/dev/null 2>&1; then
        _existing=$(crontab -l 2>/dev/null | grep -v "uniproxy-autostart" || true)
        if [ -n "$_existing" ]; then
            printf '%s\n@reboot %s\n' "$_existing" "$HOOK_LINE" | crontab -
        else
            printf '@reboot %s\n' "$HOOK_LINE" | crontab -
        fi
        echo "uniproxy autostart enabled in crontab (@reboot)"
        return 0
    fi

    echo "[error] no systemd, $RC_LOCAL, or crontab found; please configure '$DIR/uniproxy.sh start' on boot manually" >&2
    return 1
}

device_autostart_disable() {
    _changed=0

    if [ -f "$SYSTEMD_UNIT" ]; then
        if command -v systemctl >/dev/null 2>&1; then
            systemctl disable uniproxy.service >/dev/null 2>&1 || true
        fi
        rm -f "$SYSTEMD_UNIT"
        if command -v systemctl >/dev/null 2>&1; then
            systemctl daemon-reload >/dev/null 2>&1 || true
        fi
        echo "uniproxy autostart removed from systemd ($SYSTEMD_UNIT)"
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

    if command -v crontab >/dev/null 2>&1 && crontab -l 2>/dev/null | grep -q "uniproxy-autostart"; then
        _rest=$(crontab -l 2>/dev/null | grep -v "uniproxy-autostart" || true)
        if [ -n "$_rest" ]; then
            printf '%s\n' "$_rest" | crontab -
        else
            crontab -r 2>/dev/null || true
        fi
        echo "uniproxy autostart removed from crontab"
        _changed=1
    fi

    if [ "$_changed" -eq 0 ]; then
        echo "uniproxy autostart is not enabled"
    fi
}

device_autostart_status() {
    if [ -f "$SYSTEMD_UNIT" ]; then
        if command -v systemctl >/dev/null 2>&1 && systemctl is-enabled uniproxy.service >/dev/null 2>&1; then
            echo "autostart: enabled (systemd: $SYSTEMD_UNIT)"
            return 0
        fi
        echo "autostart: disabled (systemd unit exists but not enabled)"
        return 0
    fi
    if [ -f "$RC_LOCAL" ] && grep -q "uniproxy-autostart" "$RC_LOCAL" 2>/dev/null; then
        echo "autostart: enabled ($RC_LOCAL)"
        return 0
    fi
    if command -v crontab >/dev/null 2>&1 && crontab -l 2>/dev/null | grep -q "uniproxy-autostart"; then
        echo "autostart: enabled (crontab @reboot)"
        return 0
    fi
    echo "autostart: disabled"
}
