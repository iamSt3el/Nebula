#!/bin/bash
set -e
cd "$(dirname "$0")"

CXX="${CXX:-g++}"
need=()
command -v "$CXX" >/dev/null || need+=(gcc)
command -v pkg-config >/dev/null || need+=(pkgconf)
if [[ ${#need[@]} -gt 0 ]]; then
  echo "NEEDS ${need[*]}"; exit 3
fi
if ! pkg-config --exists hyprland; then
  echo "NEEDS hyprland"; exit 3
fi
FLAGS="$(pkg-config --cflags hyprland pixman-1 libdrm hyprutils hyprlang aquamarine hyprgraphics 2>/dev/null || pkg-config --cflags hyprland pixman-1 libdrm)"

mkdir -p build
made_for="$(./motion-ctl.sh installed)"
echo "==> Building window motion for Hyprland $(pkg-config --modversion hyprland)"
"$CXX" -shared -fPIC -fno-gnu-unique -std=c++26 -O2 -Wall -Wno-deprecated-declarations $FLAGS main.cpp -o build/window-motion.so

dest="$HOME/.local/lib/hyprland"
mkdir -p "$dest"
stamp="$(date +%s)"
rm -f "$dest"/genie-*.so "$dest/genie.so" "$dest"/window-motion-*.so
cp -f build/window-motion.so "$dest/window-motion-$stamp.so"
ln -sfn "window-motion-$stamp.so" "$dest/window-motion.so"
printf '%s\n' "$made_for" > "$dest/window-motion.for"
echo "==> Installed $dest/window-motion-$stamp.so"

if ./motion-ctl.sh loaded; then
  if [[ "$made_for" == "$(./motion-ctl.sh running)" ]]; then
    echo "==> Reloading the running plugin"
    ./motion-ctl.sh reload
    qs ipc call genie refresh >/dev/null 2>&1 || true
  else
    echo "==> Hyprland was updated since you logged in. The new build starts after your next login"
  fi
fi
