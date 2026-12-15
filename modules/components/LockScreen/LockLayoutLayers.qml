pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property var context: null
    property bool preview: false
    property bool exiting: false
    property bool greeter: false
    property var cfg: LockSession.cfg
    property var sources: ({})
    property url desk: ""
    property url bar: ""

    readonly property Item authField: column.authField
    readonly property bool _animated: !root.preview
    readonly property real u: Math.min(root.width / 1920, root.height / 1080)
    readonly property real ox: (root.width - 1920 * root.u) / 2
    readonly property string _wallUrl: WallpaperTheme.wallpaperScreen !== "" ? WallpaperTheme.wallpaperScreen : ""
    readonly property bool _hasDesk: String(root.desk) !== ""
    readonly property bool _hasBar: String(root.bar) !== ""
    readonly property var _wall: root.sources?.wall ?? null
    readonly property var _rects: {
        const real = (root.sources?.rects ?? []).slice(0, 8)
        if (real.length > 0 || root._hasDesk)
            return real
        const m = 24 * root.u
        const top = 72 * root.u
        const g = 16 * root.u
        const w = root.width - 2 * m
        const h = root.height - top - m
        const lw = Math.round(w * 0.56)
        const th = Math.round(h * 0.56)
        return [
            { x: m, y: top, w: lw, h: h },
            { x: m + lw + g, y: top, w: w - lw - g, h: th },
            { x: m + lw + g, y: top + th + g, w: w - lw - g, h: h - th - g }
        ]
    }

    readonly property real _zr: 40 * Math.PI / 180
    readonly property real _xr: 58 * Math.PI / 180
    readonly property real _k: 0.44
    readonly property real _shift: 0.148 * root.width
    readonly property var _lifts: [168, 9, -150]
    readonly property real _cornerX: root.width / 2 + root._shift
        + root._k / 2 * (root.width * Math.cos(root._zr) + root.height * Math.sin(root._zr))
    readonly property real _cornerDy: -root._k / 2 * (root.width * Math.sin(root._zr) - root.height * Math.cos(root._zr)) * Math.cos(root._xr)

    readonly property real p0: tl.span(40, 950, tl.decel, 120, 600, tl.inOut)
    readonly property real p1: tl.span(130, 950, tl.decel, 60, 600, tl.inOut)
    readonly property real p2: tl.span(220, 950, tl.decel, 0, 600, tl.inOut)
    readonly property real _raw: tl.span(0, 240, tl.standard, 600, 220, tl.standard)

    function sheet(p, lift) {
        const z = -root._zr * p
        const s = 1 + (root._k - 1) * p
        const c = Math.cos(z)
        const n = Math.sin(z)
        const k = Math.cos(root._xr * p)
        const a = s * c
        const b = -s * n
        const d = s * n * k
        const e = s * c * k
        const cx = root.width / 2
        const cy = root.height / 2
        const tx = cx + root._shift * p
        const ty = cy + lift * root.u * p
        return Qt.matrix4x4(a, b, 0, tx - a * cx - b * cy,
                            d, e, 0, ty - d * cx - e * cy,
                            0, 0, 1, 0,
                            0, 0, 0, 1)
    }

    LockTimeline {
        id: tl
        animated: root._animated
        exiting: root.exiting
    }

    Item {
        width: root.width
        height: root.height
        layer.enabled: true
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, root.width + 4, root.height + 4)
        transform: Matrix4x4 { matrix: root.sheet(root.p0, root._lifts[0]) }

        ClippingRectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            radius: 72 * root.u * root.p0
            color: Colors.surfaceContainer

            Image {
                x: root._wall ? root._wall.x : 0
                width: root._wall ? root._wall.width : root.width
                height: root.height
                source: root._wallUrl
                sourceSize.width: root.preview ? 640 : 1920
                sourceSize.height: root.preview ? 360 : 1080
                fillMode: root._wall ? root._wall.fillMode : Image.PreserveAspectCrop
                asynchronous: !root._hasDesk
                cache: true
                smooth: true
            }

            Image {
                anchors.fill: parent
                visible: root._hasDesk && root._raw < 1
                opacity: 1 - root._raw
                source: root._hasDesk ? root.desk : ""
                asynchronous: false
                cache: true
                smooth: true
            }
        }
    }

    Item {
        width: root.width
        height: root.height
        layer.enabled: true
        layer.smooth: true
        transform: Matrix4x4 { matrix: root.sheet(root.p1, root._lifts[1]) }

        Repeater {
            model: root._rects

            delegate: ClippingRectangle {
                id: win
                required property var modelData
                x: win.modelData.x
                y: win.modelData.y
                width: win.modelData.w
                height: win.modelData.h
                radius: 10 + 14 * root.u * root.p1
                color: root._hasDesk ? "transparent" : Colors.surfaceContainerHigh

                Image {
                    x: -win.modelData.x
                    y: -win.modelData.y
                    width: root.width
                    height: root.height
                    visible: root._hasDesk
                    source: root._hasDesk ? root.desk : ""
                    asynchronous: false
                    cache: true
                    smooth: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: win.radius
                    color: "transparent"
                    border.width: Math.max(2, 4 * root.u)
                    border.color: Qt.alpha(Colors.surfaceText, 0.16)
                    opacity: root.p1
                }
            }
        }
    }

    Item {
        width: root.width
        height: root.height
        layer.enabled: true
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, root.width + 4, root.height + 4)
        transform: Matrix4x4 { matrix: root.sheet(root.p2, root._lifts[2]) }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            radius: 60 * root.u
            color: Qt.alpha(Colors.primary, 0.07)
            border.width: Math.max(2, 5 * root.u)
            border.color: Qt.alpha(Colors.primary, 0.45)
            opacity: tl.span(480, 420, tl.standard, 0, 160)
        }

        Image {
            anchors.fill: parent
            visible: root._hasBar && status === Image.Ready
            source: root._hasBar ? root.bar : ""
            asynchronous: false
            cache: true
            smooth: true
        }
    }

    Repeater {
        model: [
            { label: "Wallpaper", lift: 0, at: 800 },
            { label: (root.sources?.rects?.length ?? 0) > 0 ? "Windows · " + root.sources.rects.length : "Windows", lift: 1, at: 880 },
            { label: "Bar", lift: 2, at: 960 }
        ]

        delegate: LockPart {
            id: tag
            required property var modelData
            line: tl
            x: root._cornerX + 14 * root.u
            y: root.height / 2 + root._lifts[tag.modelData.lift] * root.u + root._cornerDy - height / 2
            at: tag.modelData.at
            dur: 460
            curve: tl.spring
            dx: -24 * root.u
            outDur: 140

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: tagText.implicitWidth + 36 * root.u
                height: 46 * root.u
                radius: height / 2
                color: tag.modelData.lift === 2 ? Colors.primary : Colors.surfaceContainerHighest

                CustomText {
                    id: tagText
                    anchors.centerIn: parent
                    content: tag.modelData.label
                    size: Math.round(19 * root.u)
                    weight: 500
                    customColor: tag.modelData.lift === 2 ? Colors.primaryText : Colors.surfaceText
                }
            }
        }
    }

    LockColumn {
        id: column
        x: root.ox + 96 * root.u
        y: (root.height - height) / 2
        line: tl
        context: root.context
        preview: root.preview
        greeter: root.greeter
        cfg: root.cfg
        u: root.u
        timePx: 204
        fieldWidth: 500
    }
}
