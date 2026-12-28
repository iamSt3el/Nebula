#!/bin/sh
d=${1:?}
shift
mkdir -p "$d" || exit 1

cached() {
    while [ $# -ge 2 ]; do
        [ -s "$d/$1.jpg" ] && echo "$1"
        shift 2
    done
}

config() {
    while [ $# -ge 2 ]; do
        [ -s "$d/$1.jpg" ] || printf 'url = "%s"\noutput = "%s"\n' "$2" "$d/$1.jpg.tpart"
        shift 2
    done
}

fetch() {
    config "$@" | curl -sL --fail --parallel --parallel-max 6 --retry 2 --retry-delay 1 \
        --connect-timeout 8 --max-time 25 -w '%{stderr}%{exitcode} %{filename_effective}\n' -K - 2>&1 >/dev/null |
    while read -r code f; do
        [ -n "$f" ] || continue
        if [ "$code" = 0 ] && [ -s "$f" ] && mv -f "$f" "${f%.tpart}"; then
            b=${f##*/}
            echo "${b%.jpg.tpart}"
        else
            rm -f "${f:?}"
        fi
    done
}

stop() {
    pkill -P "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null
    while [ $# -ge 2 ]; do
        id=$1
        rm -f "${d:?}/${id:?}.jpg.tpart"
        shift 2
    done
    exit 143
}

cached "$@"
fetch "$@" &
pid=$!
trap 'stop "$@"' TERM INT HUP
wait "$pid"
