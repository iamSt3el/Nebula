pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    property var hosts: []

    function register(host) {
        if (root.hosts.indexOf(host) < 0) root.hosts = root.hosts.concat([host])
    }

    function unregister(host) {
        root.hosts = root.hosts.filter(h => h !== host)
    }

    function overlaps(ax, ay, aw, ah, bx, by, bw, bh) {
        return ax < bx + bw - 0.5 && bx < ax + aw - 0.5
            && ay < by + bh - 0.5 && by < ay + ah - 0.5
    }

    function isFree(self, x, y, w, h) {
        for (let i = 0; i < root.hosts.length; i++) {
            const o = root.hosts[i]
            if (o === self) continue
            if (root.overlaps(x, y, w, h, o.homeX, o.homeY, o.width, o.height)) return false
        }
        return true
    }

    function nearestFree(self, x, y, w, h) {
        if (root.isFree(self, x, y, w, h)) return Qt.point(x, y)
        const S = WidgetSizes
        const maxC = S.gridCols * 2 - S.halvesCovering(w)
        const maxR = S.gridRows * 2 - S.halvesCovering(h)
        let best = Qt.point(x, y)
        let bestD = Infinity
        for (let c = 0; c <= maxC; c++) {
            for (let r = 0; r <= maxR; r++) {
                const cx = S.originX + c * S.colStep
                const cy = S.originY + r * S.rowStep
                const d = (cx - x) * (cx - x) + (cy - y) * (cy - y)
                if (d < bestD && root.isFree(self, cx, cy, w, h)) {
                    best = Qt.point(cx, cy)
                    bestD = d
                }
            }
        }
        return best
    }

    function firstFree(w, h) {
        const S = WidgetSizes
        const maxC = Math.max(0, S.gridCols - S.cellsCovering(w))
        const maxR = Math.max(0, S.gridRows * 2 - S.halvesCovering(h))
        for (let r = 0; r <= maxR; r++) {
            for (let c = 0; c <= maxC; c++) {
                const x = S.originX + c * S.pitch
                const y = S.originY + r * S.rowStep
                if (root.isFree(null, x, y, w, h))
                    return Qt.point(x, y)
            }
        }
        return Qt.point(S.originX, S.originY)
    }

    function spotAt(col, halfRow, w, h) {
        const S = WidgetSizes
        const c = Math.max(0, Math.min(col, S.gridCols - S.cellsCovering(w)))
        const r = Math.max(0, Math.min(halfRow, S.gridRows * 2 - S.halvesCovering(h)))
        const x = S.originX + c * S.pitch
        const y = S.originY + r * S.rowStep
        if (root.isFree(null, x, y, w, h))
            return Qt.point(x, y)
        return root.nearestFree(null, x, y, w, h)
    }

    function fitSpan(self, x, y, sizing, c, r, roomC, roomR) {
        const S = WidgetSizes
        const want = S.fit(sizing, c, r, self.portrait)
        const options = S.allowed(sizing)
        let best = null
        let bestD = Infinity
        for (let i = 0; i < options.length; i++) {
            const o = options[i]
            if (o.width > roomC || o.height > roomR) continue
            const d = (o.width - want.width) * (o.width - want.width) + (o.height - want.height) * (o.height - want.height)
            if (d < bestD && root.isFree(self, x, y, S.span(o.width), S.span(o.height))) {
                best = o
                bestD = d
            }
        }
        return best ?? want
    }
}
