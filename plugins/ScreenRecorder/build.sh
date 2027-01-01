#!/bin/bash
set -e
cd "$(dirname "$0")"

_CXX=$(command -v g++ 2>/dev/null || command -v clang++ 2>/dev/null || true)
need=()
[[ -n "$_CXX" ]] || need+=(gcc)
command -v cmake >/dev/null || need+=(cmake)
command -v make >/dev/null || need+=(make)
if [[ ${#need[@]} -gt 0 ]]; then
  echo "NEEDS ${need[*]}"; exit 3
fi

echo "==> Building the screen recorder..."
src="$(pwd -P)"
cache="build/CMakeCache.txt"
if [[ -f "$cache" ]]; then
  cached="$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$cache")"
  if [[ "$cached" != "$src" ]]; then
    echo "==> Build folder was made for ${cached:-another folder}, starting it fresh"
    rm -rf build
  fi
fi
mkdir -p build && cd build

cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER="$_CXX"
make -j2

echo "==> Installing to ~/.local/lib/qt6/qml/ScreenRecorder/ ..."
mkdir -p "$HOME/.local/lib/qt6/qml"
cmake --install .

echo "==> Done"
