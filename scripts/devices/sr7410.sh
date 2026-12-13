# Device profile: sr7410 (ZTE BE7200 Pro+ / ZXSLC SR7410)
# Manages boot autostart only; install directory ($DIR) is determined by uniproxy.sh.

HOOK_FILE="${UNIPROXY_HOOK_FILE:-/Plugin/dlspeed_rt/dlspeed_monitor.sh}"

device_autostart_enable() {
    [ -f "$HOOK_FILE" ] || { echo "[error] hook file not found: $HOOK_FILE" >&2; return 1; }
    LINE="[ -x \"$DIR/uniproxy.sh\" ] && \"$DIR/uniproxy.sh\" start & # uniproxy-autostart"
    if grep -Fq "$LINE" "$HOOK_FILE" 2>/dev/null; then
        echo "uniproxy autostart already enabled in $HOOK_FILE"
        return 0
    fi
    grep -q "while true" "$HOOK_FILE" 2>/dev/null || { echo "[error] cannot find 'while true' in $HOOK_FILE; please add autostart manually" >&2; return 1; }

    _rc=0
    grep -v "uniproxy-autostart" "$HOOK_FILE" > "${HOOK_FILE}.clean" || _rc=$?
    if [ "$_rc" -gt 1 ]; then
        rm -f "${HOOK_FILE}.clean"
        echo "[error] failed to read $HOOK_FILE" >&2
        return 1
    fi

    awk -v line="$LINE" '!done && /while true/ { print line; done=1 } { print }' "${HOOK_FILE}.clean" > "${HOOK_FILE}.tmp" \
        && grep -q "uniproxy-autostart" "${HOOK_FILE}.tmp" \
        && mv "${HOOK_FILE}.tmp" "$HOOK_FILE" && chmod +x "$HOOK_FILE" \
        || { rm -f "${HOOK_FILE}.clean" "${HOOK_FILE}.tmp"; echo "[error] failed to update $HOOK_FILE" >&2; return 1; }
    rm -f "${HOOK_FILE}.clean"
    echo "uniproxy autostart enabled in $HOOK_FILE"
}

device_autostart_disable() {
    if [ ! -f "$HOOK_FILE" ] || ! grep -q "uniproxy-autostart" "$HOOK_FILE" 2>/dev/null; then
        echo "uniproxy autostart is not enabled in $HOOK_FILE"
        return 0
    fi
    _rc=0
    grep -v "uniproxy-autostart" "$HOOK_FILE" > "${HOOK_FILE}.tmp" || _rc=$?
    if [ "$_rc" -gt 1 ]; then
        rm -f "${HOOK_FILE}.tmp"
        echo "[error] failed to update $HOOK_FILE" >&2
        return 1
    fi
    mv "${HOOK_FILE}.tmp" "$HOOK_FILE" && chmod +x "$HOOK_FILE" \
        || { rm -f "${HOOK_FILE}.tmp"; echo "[error] failed to update $HOOK_FILE" >&2; return 1; }
    echo "uniproxy autostart disabled (removed from $HOOK_FILE)"
}

device_autostart_status() {
    if [ -f "$HOOK_FILE" ] && grep -q "uniproxy-autostart" "$HOOK_FILE" 2>/dev/null; then
        echo "autostart: enabled ($HOOK_FILE)"
    else
        echo "autostart: disabled"
    fi
}
