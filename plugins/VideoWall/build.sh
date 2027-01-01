#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "==> Building nebula-videowall..."

_CC=$(command -v cc 2>/dev/null || command -v gcc 2>/dev/null || command -v clang 2>/dev/null || true)
PKGS="wayland-client libavformat libavcodec libavutil libva"
need=()
[[ -n "$_CC" ]] || need+=(gcc)
command -v pkg-config >/dev/null || need+=(pkgconf)
command -v wayland-scanner >/dev/null || need+=(wayland)
if command -v pkg-config >/dev/null; then
  pkg-config --exists wayland-protocols || need+=(wayland-protocols)
  pkg-config --exists libavformat libavcodec libavutil || need+=(ffmpeg)
  pkg-config --exists libva || need+=(libva)
fi
if [[ ${#need[@]} -gt 0 ]]; then
  echo "NEEDS ${need[*]}"; exit 3
fi

WP="$(pkg-config --variable=pkgdatadir wayland-protocols)"
mkdir -p build/gen
gen() {
  wayland-scanner client-header "$1" "build/gen/$2-client-protocol.h"
  wayland-scanner private-code "$1" "build/gen/$2-protocol.c"
}
gen "$WP/stable/linux-dmabuf/linux-dmabuf-v1.xml" linux-dmabuf-v1
gen "$WP/stable/viewporter/viewporter.xml" viewporter
gen "$WP/staging/alpha-modifier/alpha-modifier-v1.xml" alpha-modifier-v1
gen "$WP/stable/xdg-shell/xdg-shell.xml" xdg-shell
gen protocol/wlr-layer-shell-unstable-v1.xml wlr-layer-shell-unstable-v1

"$_CC" -O2 -Wall -Wextra -Ibuild/gen $(pkg-config --cflags $PKGS) \
  videowall.c build/gen/*-protocol.c \
  -o build/nebula-videowall $(pkg-config --libs $PKGS) -lm

echo "==> Built $(pwd)/build/nebula-videowall"
