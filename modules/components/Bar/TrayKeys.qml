import QtQuick
import qs.modules.utils

QtObject {
    id: book

    property var front: []
    property BarLane lane: null
    property bool ready: false
    property var known: []
    property var keys: []
    property var leavingKeys: ({})
    property int nextKey: 0
    property int keyRev: 0
    readonly property ListModel cells: ListModel {}

    onFrontChanged: if (book.ready) book.sync()

    function start() {
        book.sync()
        book.ready = true
        book.lane.ready = true
    }

    function sync() {
        const seen = book.known.slice()
        const ids = book.front.map(t => {
            let k = seen.find(e => e.item === t)
            if (!k) {
                k = { key: "t" + book.nextKey++, item: t }
                seen.push(k)
            }
            return k.key
        })
        book.known = seen.filter(e => ids.indexOf(e.key) >= 0)
        book.keys = ids
        book.keyRev++
        BarLayout.syncAnimated(book.cells, ids, "key", book.leavingKeys)
        book.lane.rev++
    }

    function itemOf(key) {
        book.keyRev
        const e = book.known.find(k => k.key === key)
        return e ? e.item : null
    }

    function drop(key) {
        Qt.callLater(() => {
            BarLayout.dropLeaving(book.cells, book.keys, "key", book.leavingKeys, key)
            book.lane.rev++
        })
    }
}
