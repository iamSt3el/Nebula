import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

ColumnLayout {
    id: itemMain
    required property Item host

    Layout.fillWidth: true
    spacing: 10
    visible: host.itemPage

    readonly property var entry: BarLayout.entry(host.selected)
    readonly property var options: {
        const all = itemMain.entry && itemMain.entry.options ? itemMain.entry.options : []
        return host.loose && !host.anchorPage ? all.filter(o => o.setting || o.type === "heading") : all
    }
    readonly property var blk: host.itemPage && !host.dashPage && !host.loose
        ? (BarLayout.allBlocks.find(b => b.id !== "__sys" && b.items.indexOf(host.selected) >= 0) ?? null) : null
    readonly property string edgeName: itemMain.blk ? itemMain.blk.edge.charAt(0).toUpperCase() + itemMain.blk.edge.slice(1) : ""
    readonly property var states: BarLayout.statesFor(host.selected)

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 2
        spacing: 12

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            radius: 15
            color: Colors.primaryContainer

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: itemMain.entry ? itemMain.entry.icon : "widgets"
                iconSize: 24
                fill: 1
                customColor: Colors.primaryContainerText
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 100000
            spacing: 0

            CustomText {
                Layout.fillWidth: true
                content: itemMain.entry ? itemMain.entry.label : host.selected
                elide: Text.ElideRight
                size: 17
                weight: 600
            }
            CustomText {
                Layout.fillWidth: true
                content: host.anchorPage && !host.loose ? "Pops out beside its block"
                    : host.loose ? "Not in your bar · panel settings only"
                    : itemMain.blk ? itemMain.edgeName + " edge · " + (itemMain.blk.items.length === 1 ? "its own block" : BarLayout.blockName(itemMain.blk.id))
                    : "Bar item"
                elide: Text.ElideRight
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        M3IconButton {
            icon: "close"
            tip: "Close · Esc"
            onClicked: if (host.editor) host.editor.drawerMode = ""
        }
    }

    CustomText {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        visible: host.anchorPage
        wrapMode: Text.WordWrap
        content: host.loose
            ? (host.osdPage ? "Not placed, so it opens at the centre of the " + BarLayout.sysEdge + " edge. Drag OSD from Add onto a block to move it."
                            : "Not placed. Drag Popups from Add onto a block to choose where they appear.")
            : "Nothing shows in the bar. Drag the pin to another block to move it."
        size: 12
        customColor: Colors.surfaceVariantText
    }

    RowLayout {
        Layout.fillWidth: true
        visible: host.anchorPage
        spacing: 8

        M3Button {
            Layout.fillWidth: true
            icon: host.osdPage ? "volume_up" : "send"
            label: host.osdPage ? "Show volume" : "Test popup"
            onClicked: host.osdPage ? BarLayout.testOsd("volume") : BarLayout.testPopup(false)
        }
        M3Button {
            Layout.fillWidth: true
            variant: "tonal"
            icon: host.osdPage ? "brightness_6" : "priority_high"
            label: host.osdPage ? "Show brightness" : "Urgent one"
            onClicked: host.osdPage ? BarLayout.testOsd("brightness") : BarLayout.testPopup(true)
        }
    }

    Item {
        id: previewStrip
        Layout.preferredHeight: 0
        visible: false

        Item {
            id: stubHost
            width: 0
            height: 0
            visible: false
            readonly property bool editing: false
            readonly property bool split: host.splitItem
            readonly property real barH: Appearance.size.barHeight
            readonly property color plateFill: host.plateFill
            readonly property real maxWidth: -1
            readonly property real fixedWidth: 0
            function hoverOpen(kind, item) {}
            function openPanel(kind, item) {}
            function closePanel() {}
        }

        Loader {
            id: previewLoader
            anchors.centerIn: parent
            enabled: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            source: host.selected !== "" && !host.dashPage ? BarLayout.urlFor(host.selected) : ""
            onWidthChanged: host.previewW = previewLoader.width
            onHeightChanged: host.previewH = previewLoader.height
            onStatusChanged: if (previewLoader.status !== Loader.Ready)
                host.previewSizable = false
            onLoaded: {
                item.host = stubHost
                if ("itemId" in item)
                    item.itemId = host.selected
                host.previewSizable = item.iconSizable === true
            }
        }
    }

    EditSpecList {
        visible: itemMain.options.length > 0 && host.selected !== "dashboard"
        instanceId: host.selected
        specs: itemMain.options
        getter: function(key) { return host.optValue(key) }
        setter: function(key, v) { host.setOptValue(key, v) }
        onOpenSection: spec => host.openPage("section", spec)
        onOpenSpec: spec => host.openPage("spec", spec)
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        visible: previewRow.visible || opensRow.visible

        EditListRow {
            id: previewRow
            visible: itemMain.states.length > 0 && !host.loose
            icon: "preview"
            label: "Preview"

            EditDropdown {
                options: [{ value: "", label: "Live" }].concat(itemMain.states.map(s => ({ value: s.key, label: s.label })))
                current: BarLayout.previewOf(host.selected)
                onPicked: v => BarLayout.setPreview(host.selected, v)
            }
        }

        EditListRow {
            id: opensRow
            visible: host.itemPage && !host.dashPage && BarLayout.hasOpenChoice(host.selected)
            icon: "ads_click"
            label: "Opens its panel on"

            EditDropdown {
                options: [{ value: "click", label: "Click" }, { value: "hover", label: "Hover" }]
                current: BarLayout.openOn(host.selected)
                onPicked: v => BarLayout.setOpenOn(host.selected, v)
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        visible: !host.chromeless || host.groupPage

        EditListRow {
            visible: host.groupPage
            icon: "join_inner"
            label: "Items in the group"
            value: host.groupMembers.length === 0 ? "Empty" : host.groupMembers.length === 1 ? "1 item" : host.groupMembers.length + " items"
            nav: true
            onClicked: host.openPage("group", null)
        }
        EditListRow {
            visible: !host.chromeless
            icon: "palette"
            label: "Look"
            value: host.lookSummary
            nav: true
            onClicked: host.openPage("look", null)
        }
        EditListRow {
            visible: !host.chromeless
            icon: "space_bar"
            label: "Space around it"
            value: host.selMargin[0] + " · " + host.selMargin[1] + " px"
            nav: true
            onClicked: host.openPage("space", null)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        visible: itemMain.blk !== null

        EditListRow {
            icon: itemMain.blk && (itemMain.blk.edge === "left" || itemMain.blk.edge === "right") ? "dock_to_left" : "dock_to_bottom"
            label: itemMain.edgeName + " edge"
            value: "Settings"
            nav: true
            onClicked: {
                const e = host.editor
                const b = itemMain.blk
                if (!e || !b)
                    return
                host.returnItem = host.selected
                host.edgeSide = b.edge
                host.tab = "edges"
                e.drawerMode = "settings"
                e.selectedItem = ""
            }
        }
        EditListRow {
            visible: !!itemMain.blk && itemMain.blk.items.indexOf(host.selected) > 0
            icon: "call_split"
            label: "Start a new block here"
            clickable: true
            onClicked: {
                const e = host.editor
                const b = itemMain.blk
                if (!e || !b)
                    return
                const id = host.selected
                const blockId = b.id
                e.drawerMode = ""
                e.selectedItem = ""
                Qt.callLater(() => BarLayout.splitBlockAt(blockId, id))
            }
        }
    }
}
