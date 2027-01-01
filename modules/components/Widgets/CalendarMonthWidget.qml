pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "calendarMonth"
    tile: WidgetSizes.large
    defaultPos: Qt.point(585, 605)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property int startDay: (SettingsConfig.widgets.calendarMonthMonday ?? true) ? 1 : 0
    property int offset: 0

    readonly property var shown: new Date(cal.year, cal.monthIndex + root.offset, 1)
    readonly property int shownYear: root.shown.getFullYear()
    readonly property int shownMonth: root.shown.getMonth()
    readonly property bool pastMonth: root.offset < 0
    onShownYearChanged: if (!root.preview) ServiceClock.ensureHolidaysForYear(root.shownYear)

    readonly property var cells: {
        ServiceClock.holidayData
        return ServiceClock.generateCalendarGrid(root.shownYear, root.shownMonth, root.startDay)
    }
    readonly property int weeks: Math.ceil(root.cells.length / 7)

    readonly property var weekLetters: {
        const base = ["S", "M", "T", "W", "T", "F", "S"]
        const out = []
        for (let i = 0; i < 7; i++)
            out.push(base[(i + root.startDay) % 7])
        return out
    }

    optionsComponent: Component {
        CalendarOptionList {
            model: [{ key: "calendarMonthMonday", label: "Start on Monday", sub: "Off starts the week on Sunday", def: true }]
        }
    }

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Item {
            id: head
            x: root.px(14)
            y: root.px(14)
            width: parent.width - root.px(28)
            height: root.px(36)

            CustomText {
                id: title
                x: root.px(6)
                anchors.verticalCenter: parent.verticalCenter
                content: root.compact ? cal.monthNames[root.shownMonth].slice(0, 3) : cal.monthNames[root.shownMonth]
                family: root.display
                renderType: Text.QtRendering
                size: root.px(root.compact ? 18 : 24)
                weight: 400

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.lifted && !root.preview && root.offset !== 0
                    visible: enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.offset = 0
                }
            }

            CustomText {
                anchors.left: title.right
                anchors.leftMargin: root.px(8)
                anchors.baseline: title.baseline
                visible: !root.compact
                content: root.shownYear
                size: root.px(13)
                customColor: Colors.surfaceVariantText
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.px(2)

                Repeater {
                    model: [{ icon: "chevron_left", step: -1 }, { icon: "chevron_right", step: 1 }]

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: nav
                        required property var modelData
                        required property int index

                        readonly property real inner: root.px(navArea.pressed ? 18 : 8)

                        width: root.px(root.compact ? 30 : 40)
                        height: root.px(root.compact ? 30 : 36)
                        color: navArea.pressed ? Colors.secondaryContainer
                            : navArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                        topLeftRadius: root.px(nav.index === 0 ? 18 : nav.inner)
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: root.px(nav.index === 1 ? 18 : nav.inner)
                        bottomRightRadius: topRightRadius

                        Behavior on topLeftRadius { SpatialAnim { speed: "fast" } }
                        Behavior on topRightRadius { SpatialAnim { speed: "fast" } }

                        MaterialIconSymbol {
                            anchors.centerIn: parent
                            content: nav.modelData.icon
                            iconSize: root.px(20)
                        }

                        MouseArea {
                            id: navArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.lifted && !root.preview
                            visible: enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.offset += nav.modelData.step
                        }
                    }
                }
            }
        }

        Row {
            id: letters
            x: root.px(14)
            anchors.top: head.bottom
            anchors.topMargin: root.px(8)
            width: parent.width - root.px(28)
            height: root.px(18)

            Repeater {
                model: root.weekLetters

                CustomText {
                    required property string modelData
                    width: letters.width / 7
                    height: letters.height
                    horizontalAlignment: Text.AlignHCenter
                    content: modelData
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.surfaceVariantText
                }
            }
        }

        Grid {
            id: grid
            x: root.px(14)
            anchors.top: letters.bottom
            anchors.topMargin: root.px(4)
            width: parent.width - root.px(28)
            columns: 7

            readonly property real cellW: width / 7
            readonly property real cellH: Math.floor(Math.min(root.px(72), (card.height - y - root.px(10)) / Math.max(1, root.weeks)))

            Repeater {
                model: root.cells

                Item {
                    id: cell
                    required property var modelData

                    readonly property bool inMonth: cell.modelData.isCurrentMonth
                    readonly property bool today: cell.inMonth && cell.modelData.isToday
                    readonly property bool holiday: cell.inMonth && cell.modelData.isHoliday && !cell.today
                    readonly property bool gone: root.pastMonth || (root.offset === 0 && cell.modelData.day < cal.day)

                    width: grid.cellW
                    height: grid.cellH
                    opacity: cell.inMonth ? 1 : 0

                    Loader {
                        anchors.centerIn: parent
                        active: cell.today
                        visible: active
                        sourceComponent: MaterialShapes.ShapeCanvas {
                            width: Math.min(grid.cellH, grid.cellW, root.px(34))
                            height: width
                            roundedPolygon: "cookie12"
                            color: Colors.primary
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.centerIn: parent
                        visible: cell.holiday
                        width: Math.min(grid.cellH - root.px(4), grid.cellW - root.px(2), root.px(30))
                        height: width
                        radius: root.px(10)
                        color: Colors.surfaceContainerHigh
                    }

                    CustomText {
                        anchors.centerIn: parent
                        content: cell.modelData.day
                        size: root.px(root.compact ? 11 : 13)
                        weight: cell.today ? 700 : cell.holiday ? 600 : 400
                        customColor: cell.today ? Colors.primaryText
                            : cell.holiday ? Colors.primary
                            : cell.gone ? Colors.outline : Colors.surfaceText
                    }
                }
            }
        }
    }
}
