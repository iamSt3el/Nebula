pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Widgets

Column {
    id: root

    required property LockTimeline line
    property var context: null
    property bool preview: false
    property bool greeter: false
    property var cfg: LockSession.cfg
    property real u: 1
    property real timePx: 280
    property int lead: 340
    property real fieldWidth: 520

    readonly property Item authField: auth

    spacing: 28 * root.u

    ClockParts { id: clock }
    LockStatusModel { id: status }

    Column {
        spacing: 0

        LockPart {
            line: root.line
            visible: root.cfg.showDate !== false
            at: root.lead
            dur: 520
            curve: root.line.spring
            dy: 26 * root.u

            CustomText {
                content: LockSession.weekday + ", " + LockSession.dayNum + " " + LockSession.month
                size: Math.round(30 * root.u)
                weight: 500
                customColor: Colors.primary
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
        }

        LockPart {
            line: root.line
            at: root.lead + 60
            dur: 560
            curve: root.line.spring
            dy: 30 * root.u

            LockTimeText {
                hour: clock.hourPad
                minute: clock.minute
                color: Colors.surfaceText
                family: SettingsConfig.general.displayFont ?? "Titan One"
                pixelSize: Math.round(root.timePx * root.u)
                weight: 400
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
        }
    }

    LockPart {
        line: root.line
        at: root.lead + 140
        dur: 520
        curve: root.line.spring
        dy: 26 * root.u

        LockWho {
            u: root.u
            cfg: root.cfg
            greeter: root.greeter
            preview: root.preview
        }
    }

    LockPart {
        line: root.line
        at: root.lead + 200
        dur: 520
        curve: root.line.spring
        dy: 26 * root.u

        LockAuthField {
            id: auth
            context: root.context
            variant: "filled"
            fieldWidth: root.fieldWidth * root.u
            fieldHeight: 84 * root.u
            fieldRadius: 42 * root.u
            fieldColor: Colors.surfaceContainerHigh
            placeholder: root.greeter ? "Sign in as " + LockSession.user : "Password"
            placeholderColor: Colors.surfaceVariantText
            placeholderSize: Math.round(23 * root.u)
            submitAlways: true
        }
    }

    LockPart {
        line: root.line
        visible: root.cfg.showStatus !== false && !root.greeter && status.entries.length > 0
        at: root.lead + 260
        dur: 520
        curve: root.line.spring
        dy: 26 * root.u

        LockChips {
            u: root.u
            entries: status.entries
        }
    }
}
