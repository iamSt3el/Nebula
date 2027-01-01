import QtQuick
import ScreenRecorder

QtObject {
    id: root

    readonly property bool recording: ScreenRecorder.recording
    readonly property string mode: ScreenRecorder.mode
    readonly property int elapsed: ScreenRecorder.elapsed
    readonly property string filename: ScreenRecorder.filename
    signal finished(int duration)
    signal failed(string reason, bool kept)

    function start(command, mode, filename) {
        ScreenRecorder.start(command, mode, filename)
    }

    function stop() {
        ScreenRecorder.stop()
    }

    readonly property Connections link: Connections {
        target: ScreenRecorder
        function onRecordingStopped(duration) { root.finished(duration) }
        function onRecordingFailed(reason, kept) { root.failed(reason, kept) }
    }
}
