import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditListRow {
    id: r

    property Item owner: null
    property var spec: ({})
    property bool inList: true

    readonly property string kind: r.spec.type ?? ""
    readonly property var cur: r.owner && r.kind !== "heading" ? r.owner.getter(r.spec.key) : undefined
    readonly property bool shown: !r.owner || r.owner.shownSpec(r.spec)
    readonly property bool foldedHead: r.kind === "heading" && !!r.owner && r.owner.section === "" && r.owner.folded[r.spec.key] === true
    readonly property bool choiceKind: r.kind === "choice" || r.kind === "grid"
    readonly property bool hasAuto: r.kind === "slider" && !!r.spec.auto
    readonly property bool isAuto: r.hasAuto && (r.cur ?? 0) < 0

    readonly property var icons: ({
        style: "palette", look: "palette", fill: "format_color_fill", role: "colors", color: "colors",
        sort: "sort", position: "open_in_full", place: "open_in_full", panel: "web_asset",
        iconSize: "photo_size_select_small", size: "straighten", width: "width", height: "height",
        radius: "rounded_corner", thickness: "line_weight", bars: "bar_chart",
        showLabel: "label", label: "label", text: "text_fields", symbol: "emoji_symbols", command: "terminal",
        interval: "timer", bold: "format_bold", action: "touch_app", motion: "animation", speed: "speed",
        shape: "interests", artShape: "interests", numbers: "pin", lines: "notes", icon: "image",
        tint: "format_color_fill", visible: "visibility", hideIdle: "visibility_off", chip: "circle",
        timeout: "timer", cards: "stacks", group: "workspaces", sticky: "push_pin",
        hModes: "manage_search", hSections: "dashboard_customize"
    })
    readonly property var kindIcons: ({
        toggle: "toggle_on", choice: "list", grid: "list", slider: "tune", text: "text_fields",
        shape: "interests", buttons: "apps", heading: "folder_open"
    })

    function set(v) {
        if (r.owner)
            r.owner.setter(r.spec.key, v)
    }

    function shapeName(n) {
        if (!n)
            return "None"
        const w = String(n).replace(/([A-Z0-9]+)/g, " $1").trim().toLowerCase()
        return w.charAt(0).toUpperCase() + w.slice(1)
    }

    visible: r.inList && r.shown
    section: r.kind === "heading" && !r.foldedHead
    nav: r.foldedHead || r.kind === "shape" || r.kind === "buttons"
    clickable: r.nav || r.kind === "toggle"
    icon: r.icons[r.spec.key] ?? r.kindIcons[r.kind] ?? ""
    label: r.owner ? r.owner.cleanLabel(r.spec.label) : (r.spec.label ?? "")
    sub: r.kind === "heading" ? "" : (r.spec.sub ?? "")
    value: r.foldedHead && r.owner ? r.owner.summary(r.spec.key)
        : r.kind === "shape" ? r.shapeName(r.cur)
        : r.kind === "buttons" ? ((r.cur && r.cur.length) ? r.cur.length + " chosen" : "None")
        : ""

    onClicked: {
        if (!r.owner)
            return
        if (r.foldedHead)
            r.owner.openSection(r.spec)
        else if (r.kind === "shape" || r.kind === "buttons")
            r.owner.openSpec(r.spec)
        else if (r.kind === "toggle")
            r.set(r.cur !== true)
    }

    CustomToogle {
        visible: r.kind === "toggle"
        isToggleOn: r.cur === true
        onToggled: state => r.set(state)
    }

    EditDropdown {
        visible: r.choiceKind
        options: r.choiceKind ? (r.spec.choices ?? []) : []
        current: r.cur
        onPicked: v => r.set(v)
    }

    EditStepper {
        visible: r.kind === "slider"
        boxWidth: 116
        boxColor: Colors.surfaceContainerHighest
        value: r.isAuto ? (r.spec.min ?? 0) : (r.cur ?? r.spec.default ?? r.spec.min ?? 0)
        from: r.spec.min ?? 0
        to: r.spec.max ?? 1
        stepSize: r.spec.step ?? 1
        unit: r.spec.unit ?? ""
        canAuto: r.hasAuto
        autoBelow: true
        isAuto: r.isAuto
        autoText: r.hasAuto ? String(r.spec.auto) : "Auto"
        onPicked: v => {
            if (v !== r.cur)
                r.set(v)
        }
        onAutoPicked: r.set(-1)
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        visible: r.kind === "text"
        Layout.preferredWidth: 140
        Layout.preferredHeight: 34
        radius: 17
        color: Colors.surfaceContainerHighest
        border.width: field.activeFocus ? 2 : 0
        border.color: Colors.primary

        TextInput {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: field
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            color: Colors.surfaceText
            selectionColor: Qt.alpha(Colors.primary, 0.35)
            font.pixelSize: 13
            font.family: Appearance.fontFamily
            text: r.kind === "text" ? String(r.cur ?? "") : ""
            onEditingFinished: {
                if (field.text !== String(r.cur ?? ""))
                    r.set(field.text)
            }
        }

        CustomText {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: field.text === "" && !field.activeFocus
            content: r.spec.placeholder ?? ""
            size: 12
            customColor: Colors.outline
        }
    }
}
