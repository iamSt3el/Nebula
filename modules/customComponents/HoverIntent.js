.pragma library

function select(holder, nav, item, x, y, index) {
    const p = item.mapToItem(null, x, y)
    const moved = holder.hoverAt.x >= 0 && (Math.abs(p.x - holder.hoverAt.x) > 0.5 || Math.abs(p.y - holder.hoverAt.y) > 0.5)
    holder.hoverAt = Qt.point(p.x, p.y)
    if (moved && nav.activeIndex !== index)
        nav.activeIndex = index
}
