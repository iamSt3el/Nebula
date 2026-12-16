import QtQuick

Item {
    id: pager

    property string page: ""
    property int depth: 0
    property int fromDepth: 0
    readonly property bool isEditPager: true
    readonly property Item current: {
        const kids = pager.children
        for (let i = 0; i < kids.length; i++)
            if (kids[i].isEditPage === true && kids[i].name === pager.page)
                return kids[i]
        return null
    }

    property QtObject host: null

    function go(name) {
        if (pager.host)
            pager.host.sidePage = name
        else
            pager.page = name
    }

    function back() {
        pager.go(pager.current ? pager.current.back : "")
    }

    onPageChanged: {
        pager.fromDepth = pager.depth
        pager.depth = pager.current ? pager.current.depth : 0
    }

    implicitHeight: pager.current ? pager.current.implicitHeight : 0
}
