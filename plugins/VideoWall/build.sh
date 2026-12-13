#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "==> Building nebula-videowall..."

_CC=$(command -v cc 2>/dev/null || command -v gcc 2>/dev/null || command -v clang 2>/dev/null || true)
if [[ -z "$_CC" ]]; then
  echo "ERROR: no C compiler found (cc, gcc or clang)" >&2; exit 1
fi
PKGS="wayland-client libavformat libavcodec libavutil libva"
if ! pkg-config --exists $PKGS; then
  echo "ERROR: missing development files for: $PKGS" >&2; exit 1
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
