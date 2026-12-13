import QtQuick
import qs.modules.utils
import qs.modules.services

Item {
    id: root

    property bool preview: false
    property bool wantProcesses: false

    visible: false

    readonly property var si: root.preview ? PreviewData : ServiceSystemInfo

    Component.onCompleted: {
        if (root.preview) return
        ServiceDashData.retainSystem()
        if (root.wantProcesses) ServiceDashData.retainProcesses()
    }
    Component.onDestruction: {
        if (root.preview) return
        ServiceDashData.releaseSystem()
        if (root.wantProcesses) ServiceDashData.releaseProcesses()
    }

    function pct(v) { return Math.max(0, Math.min(100, Math.round((v ?? 0) * 100))) }
    function gb(v) { return v >= 100 ? Math.round(v) : Math.round(v * 10) / 10 }

    readonly property int cpu: root.pct(root.si.cpuUsage)
    readonly property int mem: root.pct(root.si.memUsage)
    readonly property int gpu: root.pct(root.si.gpuUsage)
    readonly property int disk: root.pct(root.si.diskUsage)
    readonly property int temp: Math.round(root.si.cpuTemp ?? 0)
    readonly property int gpuTemp: Math.round(root.si.gpuTemp ?? 0)
    readonly property real memUsed: root.si.memUsedGb ?? 0
    readonly property real memTotal: root.si.memTotalGb ?? 0
    readonly property real memCache: Math.max(0, Math.min(root.memTotal - root.memUsed,
        ((root.si.memCacheFrac ?? 0) + (root.si.memBuffersFrac ?? 0)) * root.memTotal))
    readonly property real memFree: Math.max(0, root.memTotal - root.memUsed - root.memCache)
    readonly property real diskUsed: root.si.diskUsedGb ?? 0
    readonly property real diskTotal: root.si.diskTotalGb ?? 0
    readonly property real diskFree: Math.max(0, root.diskTotal - root.diskUsed)

    readonly property var cores: (root.si.cpuCores ?? []).map(v => root.pct(v))
    readonly property int topCore: {
        let best = 0
        for (let i = 1; i < root.cores.length; i++)
            if (root.cores[i] > root.cores[best]) best = i
        return best
    }

    readonly property string cpuName: {
        const raw = String(root.si.cpuName ?? "CPU")
        const cut = raw.replace(/\((R|TM)\)/gi, "").replace(/^(AMD|Intel)\s+/i, "").replace(/\s+(with|CPU|@|\d+-Core).*$/i, "").replace(/^Core\s+/i, "").trim()
        return cut || "CPU"
    }
    readonly property string gpuName: {
        const raw = String(root.si.gpuName ?? "GPU")
        const cut = raw.replace(/^(NVIDIA|AMD|Intel)\s+/i, "").replace(/^GeForce\s+/i, "").replace(/\s*\(.*$/, "").trim()
        return cut || "GPU"
    }

    readonly property string tempWord: root.temp >= 85 ? "hot" : root.temp >= 70 ? "warm" : "cool"

    readonly property real down: root.si.netDownloadBps ?? 0
    readonly property real up: root.si.netUploadBps ?? 0

    function speedValue(bps) {
        if (bps >= 1024 * 1024) return (bps / (1024 * 1024)).toFixed(1)
        if (bps >= 1024) return String(Math.round(bps / 1024))
        return String(Math.round(bps))
    }
    function speedUnit(bps) {
        return bps >= 1024 * 1024 ? "MB/s" : bps >= 1024 ? "KB/s" : "B/s"
    }

    readonly property var cpuHist: root.preview
        ? [12, 14, 11, 16, 22, 31, 46, 38, 27, 19, 15, 13, 17, 24, 21, 16, 12, 10, 14, 19, 28, 33, 26, 18, 14, 12, 15, 21, 30, 42].map(v => v / 100)
        : ServiceDashData.cpuHist
    readonly property var downHist: root.preview
        ? [8, 12, 20, 34, 41, 38, 52, 60, 47, 30, 22, 18, 25, 39, 55, 66, 70, 58, 44, 36, 28, 31, 42, 50, 61, 57, 49, 40, 33, 38, 45, 52, 48, 44].map(v => v * 30000)
        : ServiceDashData.netDownHist
    readonly property var upHist: root.preview
        ? [6, 8, 10, 14, 12, 9, 16, 22, 18, 11, 8, 7, 10, 13, 19, 24, 20, 15, 12, 10, 9, 11, 14, 17, 21, 18, 15, 12, 10, 12, 14, 16, 13, 11].map(v => v * 13000)
        : ServiceDashData.netUpHist

    readonly property var processes: {
        if (root.preview) return [
            { name: "browser", cpu: 12 }, { name: "editor", cpu: 9 }, { name: "music", cpu: 5 }, { name: "terminal", cpu: 2 }
        ]
        return (ServiceDashData.processes ?? []).slice().sort((a, b) => b.cpu - a.cpu).slice(0, 4)
    }
}
