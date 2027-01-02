pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.modules.customComponents
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.components.Widgets

Item {
    id: root
    anchors.fill: parent

    signal closed

    implicitHeight: root.ready ? root.fullH : empty.implicitHeight + root.pad * 2
    readonly property real maxContentH: root.fullH + 160

    opacity: 0
    property real _slideX: 400
    transform: Translate { x: root._slideX }

    NumberAnimation on opacity { from: 0; to: 1; duration: 300; easing.type: Easing.OutQuad; running: true }
    NumberAnimation on _slideX { from: 400; to: 0; duration: 300; easing.type: Easing.OutCubic; running: true }

    WeatherTileData { id: wx }

    readonly property string displayFamily: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property var days: ServiceWeather.forecastDays ?? []
    readonly property bool ready: !!wx.cur

    readonly property real pad: 14
    readonly property real gap: 8
    readonly property real cardPad: 14
    readonly property real factH: 25
    readonly property real weekH: 132
    readonly property real chartH: 232
    readonly property real chartMinH: 176
    readonly property real innerW: Math.max(0, root.width - root.pad * 2)
    readonly property real innerH: Math.max(0, root.height - root.pad * 2)
    readonly property bool wide: root.innerW >= 600
    readonly property int factCols: root.wide ? 1 : 2
    readonly property int factRows: Math.ceil(root.facts.length / root.factCols)
    readonly property real nowFullH: root.cardPad * 2 + nowTop.implicitHeight + 12 + root.factRows * root.factH
    readonly property real nowLeanH: root.cardPad * 2 + nowTop.implicitHeight
    readonly property real nowH: root.wide ? root.innerH
        : root.innerH >= root.nowFullH + root.gap + root.chartMinH ? root.nowFullH
        : root.innerH >= root.nowLeanH + root.gap + root.chartMinH ? root.nowLeanH
        : root.innerH
    readonly property real sideW: root.wide ? 216 : root.innerW
    readonly property real mainW: root.wide ? root.innerW - root.sideW - root.gap : root.innerW
    readonly property real fullH: root.pad * 2 + (root.wide
        ? Math.max(root.nowFullH, root.chartH + root.gap + root.weekH)
        : root.nowFullH + root.gap + root.chartH + root.gap + root.weekH)
    readonly property real mainH: root.wide ? root.innerH : Math.max(0, root.innerH - root.nowH - root.gap)
    readonly property bool showWeek: root.dayRows.length > 0 && root.mainH >= root.chartMinH + root.gap + root.weekH
    readonly property bool showChart: root.points.length > 1 && root.mainH >= root.chartMinH

    readonly property string updatedText: {
        wx.minute
        if (ServiceWeather.isLoading) return "Updating…"
        if (ServiceWeather.hasError) return "Offline"
        if (!ServiceWeather.lastUpdated) return ""
        const mins = Math.floor((Date.now() - ServiceWeather.lastUpdated) / 60000)
        if (mins < 1) return "Just now"
        if (mins < 60) return mins + "m ago"
        return Math.floor(mins / 60) + "h ago"
    }

    readonly property string place: ServiceWeather.cityName !== "Unknown" ? ServiceWeather.cityName : ServiceWeather.location

    readonly property var facts: {
        const c = wx.cur
        if (!c) return []
        const kmh = wx.num(c.windspeedKmph)
        const vis = wx.num(c.visibility)
        return [
            { label: "Feels like", value: wx.feels + "°" },
            { label: "Humidity", value: wx.humidity + "%" },
            { label: "Wind", value: (wx.metric ? kmh + " km/h" : Math.round(kmh * 0.621) + " mph") + (wx.windFrom ? " " + wx.windFrom : "") },
            { label: "UV", value: wx.uv + ", " + wx.uvLabel.toLowerCase() },
            { label: "Pressure", value: wx.metric ? wx.num(c.pressure) + " hPa" : c.pressureInches + " in" },
            { label: "Visibility", value: wx.metric ? vis + " km" : Math.round(vis * 0.621) + " mi" }
        ]
    }

    readonly property var upcoming: {
        const out = []
        for (let d = 0; d < Math.min(3, root.days.length); d++) {
            const list = root.days[d].hourly ?? []
            for (let i = 0; i < list.length; i++) {
                const hour = Math.floor(parseInt(list[i].time) / 100)
                const abs = d * 1440 + hour * 60
                if (abs <= wx.nowMin) continue
                out.push({ abs: abs, hour: hour, temp: wx.num(wx.metric ? list[i].tempC : list[i].tempF),
                           rain: wx.num(list[i].chanceofrain) })
            }
        }
        return out
    }

    readonly property string summary: {
        if (!root.ready) return ""
        let peak = null
        let low = null
        const early = wx.nowMin < 360
        const from = early ? wx.nowMin : 1080
        const until = early ? 360 : 1800
        for (let i = 0; i < root.upcoming.length; i++) {
            const e = root.upcoming[i]
            if (e.abs < 1440 && (!peak || e.temp > peak.temp)) peak = e
            if (e.abs >= from && e.abs <= until && (!low || e.temp < low.temp)) low = e
        }
        const parts = []
        if (peak && peak.temp > wx.now) parts.push("Reaches " + peak.temp + "° by " + wx.hourLabel(peak.hour) + ".")
        if (low && low.temp < wx.now) parts.push("Down to " + low.temp + "° by " + wx.hourLabel(low.hour) + ".")
        return parts.length ? parts.join(" ") : "Staying around " + wx.now + "°."
    }

    readonly property var points: {
        if (!root.ready) return []
        const out = [{ abs: wx.nowMin, label: "Now", short: "Now", temp: wx.now, rain: wx.num(wx.cur.chanceofrain) }]
        const end = wx.nowMin + 1440
        for (let i = 0; i < root.upcoming.length; i++) {
            const e = root.upcoming[i]
            if (e.abs - wx.nowMin < 75) continue
            if (e.abs > end) break
            out.push({ abs: e.abs, label: wx.hourLabel(e.hour), short: wx.short(e.hour), temp: e.temp, rain: e.rain })
        }
        return out
    }

    readonly property var nights: {
        if (root.points.length < 2) return []
        const start = root.points[0].abs
        const end = root.points[root.points.length - 1].abs
        const sun = root.days.slice(0, 3).map(d => {
            const a = (d.astronomy ?? [])[0]
            return { rise: wx.minutesOf(a?.sunrise), set: wx.minutesOf(a?.sunset) }
        })
        const spans = []
        const add = (a, b) => {
            const s = Math.max(start, a)
            const e = Math.min(end, b)
            if (e - s > 60) spans.push({ from: s, to: e })
        }
        if (!sun.length || sun.some(s => s.rise < 0 || s.set < 0)) return []
        add(0, sun[0].rise)
        for (let i = 0; i + 1 < sun.length; i++)
            add(i * 1440 + sun[i].set, (i + 1) * 1440 + sun[i + 1].rise)
        return spans
    }

    function rankOf(code) {
        const c = parseInt(code)
        if ([200, 386, 389, 392, 395].indexOf(c) >= 0) return 6
        if ([113].indexOf(c) >= 0) return 0
        if (c === 116) return 1
        if (c === 119 || c === 122) return 2
        if ([143, 248, 260].indexOf(c) >= 0) return 3
        if ([176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].indexOf(c) >= 0) return 4
        return 5
    }

    function dayCode(list) {
        const wet = {}
        const seen = {}
        for (let i = 0; i < list.length; i++) {
            const h = Math.floor(parseInt(list[i].time) / 100)
            const r = root.rankOf(list[i].weatherCode)
            const bin = h >= 6 && h <= 18 && r >= 3 ? wet : null
            if (bin) bin[r] = { n: (bin[r]?.n ?? 0) + 1, code: list[i].weatherCode }
            if (h >= 9 && h <= 18) seen[r] = { n: (seen[r]?.n ?? 0) + 1, code: list[i].weatherCode }
        }
        const bad = Object.keys(wet).filter(k => wet[k].n > 1).sort((a, b) => b - a)
        if (bad.length) return wet[bad[0]].code
        const top = Object.keys(seen).sort((a, b) => seen[b].n - seen[a].n || b - a)
        return top.length ? seen[top[0]].code : "113"
    }

    readonly property var dayRows: root.days.slice(0, 7).map((d, i) => {
        const list = d.hourly ?? []
        return {
            label: i === 0 ? "Today" : Qt.formatDate(new Date(d.date + "T12:00:00"), "ddd"),
            icon: wx.iconFor(root.dayCode(list), false),
            hi: wx.num(wx.metric ? d.maxtempC : d.maxtempF),
            lo: wx.num(wx.metric ? d.mintempC : d.mintempF),
            rain: list.reduce((m, h) => Math.max(m, wx.num(h.chanceofrain)), 0)
        }
    })

    WeatherEmpty {
        id: empty
        anchors.fill: parent
        anchors.margins: root.pad
        visible: !root.ready
        onDone: root.closed()
    }

    Rectangle {
        id: nowCard
        visible: root.ready
        x: root.pad
        y: root.pad
        width: root.sideW
        height: root.nowH
        radius: 20
        color: Colors.primaryContainer
        clip: true

        HeroTag { key: "weatherIcon"; item: nowIcon; target: true }
        HeroTag { key: "weatherTemp"; item: nowTemp; target: true; textMorph: true }

        Column {
            id: nowTop
            x: root.cardPad
            y: root.cardPad
            width: parent.width - root.cardPad * 2
            spacing: 4

            Item {
                width: parent.width
                height: Math.max(nowIcon.implicitHeight, nowDesc.implicitHeight)

                CustomText {
                    id: nowDesc
                    anchors.left: parent.left
                    anchors.right: nowIcon.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    content: wx.desc
                    size: 17
                    weight: 600
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    customColor: Colors.primaryContainerText
                }

                MaterialIconSymbol {
                    id: nowIcon
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    content: wx.icon
                    iconSize: 30
                    fill: 1
                    customColor: Colors.primaryContainerText
                }
            }

            CustomText {
                id: nowTemp
                content: wx.now + "°"
                size: 84
                weight: 400
                family: root.displayFamily
                font.letterSpacing: -2
                elide: Text.ElideNone
                customColor: Colors.primaryContainerText
            }

            CustomText {
                width: parent.width
                content: root.summary
                size: 14
                weight: 500
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                customColor: Colors.primaryContainerText
            }
        }

        Grid {
            id: factGrid
            readonly property int fit: Math.max(0, Math.floor((nowCard.height - root.cardPad * 2 - nowTop.implicitHeight - 12) / root.factH + 0.01))
            x: root.cardPad
            width: parent.width - root.cardPad * 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.cardPad
            columns: root.factCols
            columnSpacing: 24

            Repeater {
                model: Math.min(root.facts.length, factGrid.fit * root.factCols)

                Item {
                    id: fact
                    required property int index
                    readonly property var info: root.facts[fact.index] ?? ({ label: "", value: "" })
                    width: (factGrid.width - factGrid.columnSpacing * (root.factCols - 1)) / root.factCols
                    height: root.factH

                    CustomText {
                        id: factLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        content: fact.info.label
                        size: 13
                        weight: 500
                        customColor: Colors.primaryContainerText
                    }
                    CustomText {
                        anchors.left: factLabel.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        content: fact.info.value
                        size: 14
                        weight: 600
                        customColor: Colors.primaryContainerText
                    }
                }
            }
        }
    }

    Rectangle {
        id: chartCard
        x: root.wide ? root.pad + root.sideW + root.gap : root.pad
        y: root.wide ? root.pad : nowCard.y + nowCard.height + root.gap
        width: root.mainW
        height: root.showWeek ? root.mainH - root.gap - root.weekH : root.mainH
        visible: root.showChart
        radius: 20
        color: Colors.surfaceContainerHigh

        CustomText {
            anchors.left: parent.left
            anchors.leftMargin: root.cardPad
            anchors.right: updated.left
            anchors.rightMargin: 8
            anchors.verticalCenter: refreshButton.verticalCenter
            content: "Next 24 hours"
            size: 15
            weight: 600
        }

        CustomText {
            id: updated
            anchors.right: refreshButton.left
            anchors.rightMargin: 8
            anchors.verticalCenter: refreshButton.verticalCenter
            width: Math.min(implicitWidth, chartCard.width * 0.5)
            content: [root.place, root.updatedText].filter(s => s !== "").join(", ")
            size: 12
            weight: 500
            customColor: Colors.surfaceVariantText
        }

        M3IconButton {
            id: refreshButton
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            width: 34
            height: 34
            icon: "refresh"
            iconSize: 18
            tip: "Refresh"
            onClicked: ServiceWeather.refresh()
        }

        Item {
            id: plot
            anchors.fill: parent
            anchors.topMargin: 50
            anchors.leftMargin: root.cardPad
            anchors.rightMargin: root.cardPad
            anchors.bottomMargin: 12

            readonly property real edge: 20
            readonly property real bandH: Math.max(0, plot.height - 46)
            readonly property real topY: 34
            readonly property real lowY: plot.bandH - 14
            readonly property int count: root.points.length
            readonly property int tMin: root.points.reduce((m, p) => Math.min(m, p.temp), 999)
            readonly property int tMax: root.points.reduce((m, p) => Math.max(m, p.temp), -999)
            readonly property bool tight: plot.count > 0 && plot.width / plot.count < 54

            function px(abs) {
                if (plot.count < 2) return 0
                const a = root.points[0].abs
                const b = root.points[plot.count - 1].abs
                return Math.round(plot.edge + (abs - a) / (b - a) * (plot.width - plot.edge * 2))
            }

            function py(t) {
                return Math.round(plot.lowY - (t - plot.tMin) / Math.max(1, plot.tMax - plot.tMin) * Math.max(0, plot.lowY - plot.topY))
            }

            readonly property string curve: {
                if (plot.count < 2 || plot.width <= 0) return "M 0 0"
                let s = ""
                for (let i = 0; i < plot.count; i++) {
                    const x = plot.px(root.points[i].abs)
                    const y = plot.py(root.points[i].temp)
                    if (i === 0) {
                        s = "M " + x + " " + y
                        continue
                    }
                    const ox = plot.px(root.points[i - 1].abs)
                    const oy = plot.py(root.points[i - 1].temp)
                    const m = (ox + x) / 2
                    s += " C " + m + " " + oy + " " + m + " " + y + " " + x + " " + y
                }
                return s
            }

            Repeater {
                model: root.nights

                Rectangle {
                    id: band
                    required property var modelData
                    x: plot.px(band.modelData.from)
                    width: plot.px(band.modelData.to) - band.x
                    height: plot.bandH
                    radius: 14
                    color: Colors.surfaceContainerHighest

                    CustomText {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 10
                        anchors.topMargin: 6
                        visible: band.width > 90
                        content: "Night"
                        size: 12
                        weight: 500
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Colors.primary
                    strokeWidth: 3
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin

                    PathSvg { path: plot.curve }
                }
            }

            Repeater {
                model: plot.count

                Item {
                    id: mark
                    required property int index
                    readonly property var info: root.points[mark.index] ?? root.points[0]
                    readonly property bool first: mark.index === 0
                    x: plot.px(mark.info.abs)
                    height: plot.height

                    Rectangle {
                        readonly property int dot: mark.first ? 14 : 10
                        x: -dot / 2
                        y: plot.py(mark.info.temp) - dot / 2
                        width: dot
                        height: dot
                        radius: dot / 2
                        color: mark.first ? Colors.tertiary : Colors.primary
                        border.width: 2
                        border.color: Colors.surfaceContainerHigh
                    }

                    CustomText {
                        x: Math.round(-width / 2)
                        y: plot.py(mark.info.temp) - height - 8
                        content: mark.info.temp + "°"
                        size: 14
                        weight: 600
                        elide: Text.ElideNone
                    }

                    CustomText {
                        x: Math.round(-width / 2)
                        y: plot.bandH + 6
                        content: plot.tight ? mark.info.short : mark.info.label
                        size: 12
                        weight: 500
                        elide: Text.ElideNone
                        customColor: Colors.surfaceVariantText
                    }

                    WeatherRainText {
                        x: Math.round(-width / 2)
                        y: plot.bandH + 27
                        value: mark.info.rain
                    }
                }
            }
        }
    }

    Row {
        id: week
        x: chartCard.x
        y: chartCard.y + chartCard.height + root.gap
        visible: root.showWeek
        spacing: 3

        Repeater {
            model: root.dayRows.length

            Rectangle {
                id: day
                required property int index
                readonly property var info: root.dayRows[day.index] ?? root.dayRows[0]
                readonly property bool first: day.index === 0
                readonly property bool last: day.index === root.dayRows.length - 1
                width: (root.mainW - week.spacing * (root.dayRows.length - 1)) / Math.max(1, root.dayRows.length)
                height: root.weekH
                color: Colors.surfaceContainerHigh
                topLeftRadius: day.first ? 20 : 8
                bottomLeftRadius: day.first ? 20 : 8
                topRightRadius: day.last ? 20 : 8
                bottomRightRadius: day.last ? 20 : 8

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: day.info.label
                        size: 13
                        weight: 500
                        customColor: Colors.surfaceVariantText
                    }
                    MaterialIconSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: day.info.icon
                        iconSize: 22
                        fill: 1
                    }
                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: day.info.hi + "°"
                        size: 15
                        weight: 600
                    }
                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: day.info.lo + "°"
                        size: 13
                        weight: 500
                        customColor: Colors.surfaceVariantText
                    }
                    WeatherRainText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        value: day.info.rain
                    }
                }
            }
        }
    }
}
