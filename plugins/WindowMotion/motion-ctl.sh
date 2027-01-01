#!/bin/sh
dir="$HOME/.local/lib/hyprland"
lib="$dir/window-motion.so"
[ -e "$lib" ] || [ ! -e "$dir/genie.so" ] || lib="$dir/genie.so"
run="${XDG_RUNTIME_DIR:-/tmp}"
sig="${HYPRLAND_INSTANCE_SIGNATURE:-x}"
state="$run/nebula-window-motion-$sig.path"
[ -e "$state" ] || [ ! -e "$run/nebula-genie-$sig.path" ] || state="$run/nebula-genie-$sig.path"

loaded() {
    case "$(hyprctl genie status 2>/dev/null)" in
        open*) return 0 ;;
    esac
    return 1
}

running() {
    hyprctl version -j 2>/dev/null | sed -n 's/.*"abiHash": *"\([^"]*\)".*/\1/p'
}

installed() {
    head=""
    for d in $(pkg-config --cflags-only-I hyprland 2>/dev/null | sed 's/-I//g'); do
        [ -r "$d/src/version.h" ] && head="$d/src/version.h" && break
    done
    [ -n "$head" ] || return 0
    of() { sed -n "s/^#define $1 *\"\(.*\)\"/\1/p" "$head"; }
    minor() { v="$(of "$1")"; echo "${v%.*}"; }
    echo "$(of GIT_COMMIT_HASH)_aq_$(minor AQUAMARINE_VERSION)_hu_$(minor HYPRUTILS_VERSION)_hg_$(minor HYPRGRAPHICS_VERSION)_hc_$(minor HYPRCURSOR_VERSION)_hlg_$(minor HYPRLANG_VERSION)"
}

case "$1" in
    loaded) loaded ;;
    running) running ;;
    installed) installed ;;
    state)
        if loaded; then
            echo ready
        elif [ ! -e "$lib" ]; then
            echo missing
        else
            for_="$(cat "$dir/window-motion.for" 2>/dev/null)"
            now="$(running)"
            if [ -z "$for_" ]; then
                echo old
            elif [ -z "$now" ] || [ "$for_" = "$now" ]; then
                echo ready
            elif [ "$for_" = "$(installed)" ]; then
                echo login
            else
                echo old
            fi
        fi
        ;;
    unload)
        p="$(cat "$state" 2>/dev/null)"
        [ -n "$p" ] || p="$(readlink -f "$lib")"
        [ "$2" = "keep" ] || hyprctl genie restoreall > /dev/null 2>&1
        hyprctl plugin unload "$p"
        rm -f "$state"
        ;;
    load)
        if loaded; then
            echo ok
            exit 0
        fi
        [ -e "$lib" ] || { echo "missing $lib"; exit 1; }
        real="$(readlink -f "$lib")"
        r="$(hyprctl plugin load "$real")"
        echo "$r"
        [ "$r" = "ok" ] && printf '%s\n' "$real" > "$run/nebula-window-motion-$sig.path"
        ;;
    reload)
        "$0" unload keep > /dev/null
        exec "$0" load
        ;;
    *)
        echo "usage: motion-ctl.sh load|unload|reload|loaded|state|running|installed"
        exit 1
        ;;
esac
