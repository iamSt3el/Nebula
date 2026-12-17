#!/bin/sh
state="${XDG_RUNTIME_DIR:-/tmp}/nebula-idle-dim"

ddc_buses() {
    command -v ddcutil >/dev/null 2>&1 || return 0
    ddcutil detect --brief 2>/dev/null | awk '
        /^Display/ { ok = 1; next }
        /^[^ ]/    { ok = 0; next }
        ok && /I2C bus:/ { sub(/.*\/dev\/i2c-/, ""); print; ok = 0 }'
}

case "$1" in
dim)
    level="${2:-10}"
    mkdir -p "$state"
    if [ ! -f "$state/backlight" ]; then
        now=$(brightnessctl -m 2>/dev/null | awk -F, '{ sub(/%/, "", $4); print $4; exit }')
        if [ -n "$now" ] && [ "$now" -gt "$level" ]; then
            brightnessctl -s set "${level}%" >/dev/null 2>&1 && : > "$state/backlight"
        fi
    fi
    for bus in $(ddc_buses); do
        (
            read -r _ _ _ cur max <<EOF
$(ddcutil -b "$bus" getvcp 10 --brief 2>/dev/null)
EOF
            [ -n "$cur" ] && [ -n "$max" ] || exit 0
            [ -f "$state/ddc-$bus" ] && exit 0
            want=$((max * level / 100))
            [ "$cur" -gt "$want" ] || exit 0
            echo "$cur" > "$state/ddc-$bus"
            ddcutil -b "$bus" --noverify setvcp 10 "$want" >/dev/null 2>&1
        ) &
    done
    wait
    ;;
restore)
    [ -f "$state/backlight" ] && brightnessctl -r >/dev/null 2>&1
    rm -f "$state/backlight"
    for f in "$state"/ddc-*; do
        [ -f "$f" ] || continue
        bus="${f##*/ddc-}"
        (
            ddcutil -b "$bus" --noverify setvcp 10 "$(cat "$f")" >/dev/null 2>&1
            rm -f "$f"
        ) &
    done
    wait
    ;;
*)
    echo "usage: idle_dim.sh dim LEVEL | restore" >&2
    exit 2
    ;;
esac
