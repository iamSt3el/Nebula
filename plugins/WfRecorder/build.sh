#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "==> Building WfRecorder QML plugin..."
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

_CXX=$(command -v g++ 2>/dev/null || command -v clang++ 2>/dev/null || true)
if [[ -z "$_CXX" ]]; then
  echo "ERROR: no C++ compiler found (g++ or clang++)" >&2; exit 1
fi

cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER="$_CXX"
make -j"$(nproc)"

echo "==> Installing to ~/.local/lib/qt6/qml/WfRecorder/ ..."
mkdir -p "$HOME/.local/lib/qt6/qml"
cmake --install .

echo "==> Done. Restart Quickshell to pick up the plugin."
