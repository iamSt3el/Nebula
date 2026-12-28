#!/bin/sh
part=$1
dest=$2
url=$3
tries=5
pid=

stop() {
    [ -n "$pid" ] && kill "$pid" 2>/dev/null
    rm -f "$part"
    exit 143
}
trap stop TERM INT HUP

mkdir -p "${part%/*}" "${dest%/*}" || exit 1
rm -f "$part"

n=1
while :; do
    curl -fL --progress-bar -C - --connect-timeout 10 --speed-limit 1024 --speed-time 15 -o "$part" "$url" &
    pid=$!
    wait "$pid"
    code=$?
    [ "$code" = 0 ] && [ -s "$part" ] && break
    case $code in
        5|6|7|16|18|28|33|35|52|55|56|92) ;;
        *) n=$tries ;;
    esac
    if [ "$n" -ge "$tries" ]; then
        rm -f "$part"
        [ "$code" = 0 ] && exit 1
        exit "$code"
    fi
    [ "$code" = 33 ] && rm -f "$part"
    echo "retry $n"
    sleep "$n" &
    pid=$!
    wait "$pid"
    n=$((n + 1))
done

pid=
mv -f "$part" "$dest"
