#!/bin/sh
here="$(cd "$(dirname "$0")" && pwd)"

linked() {
    ldd "$1" 2>/dev/null | grep -q "not found" && echo old || echo ready
}

echo "motion $("$here/WindowMotion/motion-ctl.sh" state)"

video="$here/VideoWall/build/nebula-videowall"
[ -x "$video" ] && echo "video $(linked "$video")" || echo "video missing"

recorder="$HOME/.local/lib/qt6/qml/ScreenRecorder"
if [ -e "$recorder/qmldir" ] && [ -e "$recorder/libscreenrecorderplugin.so" ]; then
    echo "recorder $(linked "$recorder/libscreenrecorderplugin.so")"
else
    echo "recorder missing"
fi
