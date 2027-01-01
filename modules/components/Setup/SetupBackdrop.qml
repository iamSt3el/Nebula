import Quickshell.Widgets
import QtQuick
import qs.modules.settings

Item {
    id: root

    property string picture: ""
    property bool shown: true
    property rect origin: Qt.rect(0, 0, 0, 0)
    readonly property bool covering: root.shown && (root._under !== "" || root._over !== "")

    property string _under: ""
    property string _over: ""
    property real _p: 0
    property rect _from: Qt.rect(0, 0, 0, 0)

    visible: root.opacity > 0
    opacity: root.shown ? 1 : 0

    Behavior on opacity {
        NumberAnimation { duration: M3Motion.scaled(420); easing.type: Easing.OutCubic }
    }

    function _next() {
        if (root.picture === "" || root.picture === root._over || spread.running)
            return
        if (root._over === "" && root.picture === root._under)
            return
        root._p = 0
        root._from = root.origin
        root._over = root.picture
    }

    onPictureChanged: root._next()

    Image {
        id: under

        anchors.fill: parent
        source: root.width > 0 ? root._under : ""
        sourceSize: Qt.size(root.width, root.height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        onStatusChanged: if (under.status === Image.Ready) root._settle()
    }

    function _settle() {
        if (root._over === "" || root._over !== root._under || spread.running)
            return
        root._over = ""
        Qt.callLater(root._next)
    }

    ClippingRectangle {
        id: bloom

        visible: root._over !== "" && over.status === Image.Ready
        x: root._from.x * (1 - root._p)
        y: root._from.y * (1 - root._p)
        width: root._from.width + (root.width - root._from.width) * root._p
        height: root._from.height + (root.height - root._from.height) * root._p
        radius: 44 * (1 - root._p)
        color: "transparent"

        Image {
            id: over

            x: -bloom.x
            y: -bloom.y
            width: root.width
            height: root.height
            source: root.width > 0 ? root._over : ""
            sourceSize: Qt.size(root.width, root.height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            onStatusChanged: if (over.status === Image.Ready && root._over !== root._under) spread.restart()
        }
    }

    NumberAnimation {
        id: spread

        target: root
        property: "_p"
        from: 0
        to: 1
        duration: M3Motion.scaled(700)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.emphasizedCurve
        onFinished: {
            const same = root._under === root._over
            root._under = root._over
            if (same || under.status === Image.Ready)
                root._settle()
        }
    }
}
