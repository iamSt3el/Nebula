pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import Quickshell.Services.UPower
import qs.modules.utils
import qs.modules.settings

Singleton{
    id: root
    property var powerProfiles:[
        {
            name: "Saver",
            icon: "energy_savings_leaf"
        },
        {
            name: "Balanced",
            icon: "balance"
        },
        {
            name: "Performance",
            icon: "rocket_launch"
        }
    ]
    readonly property var availableProfiles: root.powerProfiles
        .map((p, i) => ({ id: i, name: p.name, icon: p.icon }))
        .filter(p => p.id !== 2 || PowerProfiles.hasPerformanceProfile)
    property var powerProfile: PowerProfiles.profile
    property string powerProfileIcon: powerProfile === 0 ? "leaf" : "balance" 
    property real powerLevel: UPower.displayDevice.percentage
    property bool isCharging: UPowerDeviceState.Charging === UPower.displayDevice.state
    property real health: 0
    property bool _lowNotified: false
    property bool _ready: false



    Timer {
        interval: 4000
        running: true
        onTriggered: root._ready = true
    }

    readonly property bool pluggedIn: !UPower.onBattery

    onPluggedInChanged: {
        if (!root._ready || !UPower.displayDevice.isLaptopBattery)
            return
        if (pluggedIn) {
            _lowNotified = false
            //Quickshell.execDetached(["notify-send", "-i", "battery_charging_full", "Battery", "Charging — " + Math.round(powerLevel) + "%"])
            ServiceNotification.sendNotification(
                "Battery",
                "Charging - " + Math.round(powerLevel * 100) + "%",
                "Battery",
                "battery_charging_full"
            )
        } else {
            //Quickshell.execDetached(["notify-send", "-i", "battery_full", "Battery", "Unplugged — " + Math.round(powerLevel) + "%"])
            ServiceNotification.sendNotification(
                "Battery",
                "Unplugged - " + Math.round(powerLevel * 100) + "%",
                "Battery",
                "battery_full"
            )
        }
    }



    Process {
        id: healthProcess
        command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do for k in charge energy; do [ -r \"$b/${k}_full\" ] && [ -r \"$b/${k}_full_design\" ] && awk 'NR==1{full=$1} NR==2{design=$1} END{if (design > 0) printf \"%.1f\", full/design*100}' \"$b/${k}_full\" \"$b/${k}_full_design\" && exit 0; done; done"]
        running: true
        stdout: SplitParser {
            onRead: data => root.health = parseFloat(data) / 100
        }
    }
    readonly property var cell: UPower.devices.values.find(d => d && d.isLaptopBattery) ?? null
    readonly property int logBucketMs: 300000
    readonly property int logBucketMax: 288
    readonly property real logChargeRate: 1
    property bool logLoaded: false
    property bool logPlugged: false
    property real logSince: 0
    property real logStartLevel: 0
    property real logLevel: 0
    property var logBuckets: []
    property var profileDraw: ({})

    readonly property var logValues: root.logBuckets.map(b => b[1] / Math.max(1, b[2]))
    readonly property real logAverage: root.logValues.length > 0
        ? root.logValues.reduce((a, b) => a + b, 0) / root.logValues.length : 0
    readonly property real logPeak: root.logValues.length > 0 ? Math.max.apply(null, root.logValues) : 0
    readonly property real logLowest: root.logValues.length > 0 ? Math.min.apply(null, root.logValues) : 0
    readonly property real logFirst: root.logBuckets.length > 0 ? root.logBuckets[0][0] : 0
    readonly property real logLast: root.logBuckets.length > 0 ? root.logBuckets[root.logBuckets.length - 1][3] : 0

    function profileWatts(id) {
        const d = root.profileDraw[id]
        return d && d[1] >= 6 ? d[0] / d[1] : 0
    }

    function rollLog() {
        if (!root._ready || !root.logLoaded || !(root.cell?.percentage > 0))
            return
        root.logPlugged = !UPower.onBattery
        root.logSince = Date.now()
        root.logStartLevel = root.cell.percentage
        root.logLevel = root.logStartLevel
        root.logBuckets = []
        root.saveLog()
    }

    function logOutdated(level, rate) {
        if (root.logPlugged)
            return root.cell.state === UPowerDeviceState.Charging && rate >= root.logChargeRate
                && level < Math.max(root.logLevel, root.logStartLevel) - 0.015
        return level > Math.min(root.logLevel, root.logStartLevel) + 0.03
    }

    function sampleLog() {
        if (!root._ready || !root.logLoaded || !(root.cell?.percentage > 0))
            return
        if (root.logSince <= 0 || root.logPlugged !== !UPower.onBattery)
            root.rollLog()
        const rate = Math.abs(root.cell.changeRate)
        const now = Date.now()
        const level = root.cell.percentage
        if (root.logOutdated(level, rate))
            root.rollLog()
        root.logLevel = root.logPlugged ? Math.max(root.logLevel, level) : Math.min(root.logLevel, level)
        if (rate < (root.logPlugged && root.logBuckets.length === 0 ? root.logChargeRate : 0.05))
            return
        const buckets = root.logBuckets.slice()
        const last = buckets.length > 0 ? buckets[buckets.length - 1] : null
        if (last && now - last[0] < root.logBucketMs)
            buckets[buckets.length - 1] = [last[0], last[1] + rate, last[2] + 1, now]
        else
            buckets.push([now, rate, 1, now])
        while (buckets.length > root.logBucketMax)
            buckets.shift()
        root.logBuckets = buckets
        root._logDirty = true
        if (UPower.onBattery) {
            const draw = Object.assign({}, root.profileDraw)
            const d = draw[PowerProfiles.profile] ?? [0, 0]
            const keep = d[1] >= 2000 ? 0.5 : 1
            draw[PowerProfiles.profile] = [d[0] * keep + rate, d[1] * keep + 1]
            root.profileDraw = draw
        }
    }

    property bool _logDirty: false

    function saveLog() {
        if (!root.logLoaded)
            return
        root._logDirty = false
        logStore.setText(JSON.stringify({
            plugged: root.logPlugged,
            since: root.logSince,
            startLevel: root.logStartLevel,
            level: root.logLevel,
            buckets: root.logBuckets,
            profileDraw: root.profileDraw
        }))
    }

    FileView {
        id: logStore
        path: Paths.stateDir + "/battery-log.json"
        blockLoading: false
        onLoaded: {
            if (root.logLoaded)
                return
            try {
                const d = JSON.parse(text())
                root.logPlugged = !!d.plugged
                root.logSince = Number(d.since) || 0
                root.logStartLevel = Number(d.startLevel) || 0
                root.logLevel = Number(d.level) || root.logStartLevel
                const buckets = Array.isArray(d.buckets) ? d.buckets.filter(b => Array.isArray(b) && b.length === 4) : []
                while (root.logPlugged && buckets.length > 1 && buckets[0][1] / Math.max(1, buckets[0][2]) < root.logChargeRate)
                    buckets.shift()
                root.logBuckets = buckets
                root.profileDraw = d.profileDraw && typeof d.profileDraw === "object" ? d.profileDraw : {}
            } catch (e) {
                root.logBuckets = []
            }
            root.logLoaded = true
        }
        onLoadFailed: root.logLoaded = true
    }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            root.rollLog()
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root._ready && root.logLoaded
        triggeredOnStart: true
        onTriggered: root.sampleLog()
    }

    Timer {
        interval: 120000
        repeat: true
        running: root.logLoaded
        onTriggered: if (root._logDirty) root.saveLog()
    }

    Component.onDestruction: if (root._logDirty) root.saveLog()

    property string timeToFull: formatTime(UPower.displayDevice.timeToFull)
    property real changeRate: UPower.displayDevice.changeRate
    function setPowerProfile(value){
        PowerProfiles.profile = value
    }

    function formatTime(seconds) {
        var h = Math.floor(seconds / 3600);
        var m = Math.floor((seconds % 3600) / 60);
        if (h > 0)
        return `${h}h, ${m}m`;
        else
        return `${m}m`;
    }
}


