import QtQuick
import qs.modules.utils

QtObject {
    id: book

    property string role: "itemId"
    property var ids: []
    property BarLane flow: null
    property var leavingIds: ({})
    readonly property ListModel cells: ListModel {}

    onIdsChanged: if (book.flow && book.flow.ready) book.sync()

    function start() {
        book.sync()
        book.flow.ready = true
    }

    function sync() {
        BarLayout.syncAnimated(book.cells, book.ids, book.role, book.leavingIds)
        book.flow.rev++
    }

    function drop(id) {
        Qt.callLater(() => {
            BarLayout.dropLeaving(book.cells, book.ids, book.role, book.leavingIds, id)
            book.flow.rev++
        })
    }
}
