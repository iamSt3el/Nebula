import QtQuick

StageNavRow {
    id: row

    property var entry: null
    property bool on: false
    signal picked()

    title: row.entry ? row.entry.name : ""

    StageRadio {
        on: row.on
        onPicked: row.picked()
    }
}
