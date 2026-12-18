import QtQuick

// Authentic 2-column x 5-row Comcast On Demand glossy pill grid with seamless
// multi-page transitions, wraparound, PageUp/PageDown, and "More ▼ Choices" indicator.
Item {
    id: gridRoot

    // Model array: [{ label, value (optional), description, ... }]
    property var items: []
    property int currentIndex: 0
    property bool active: true
    property int rowsPerPage: 5
    readonly property int cols: 2
    readonly property int pageSize: rowsPerPage * cols

    readonly property int totalPages: Math.max(1, Math.ceil(items.length / pageSize))
    readonly property int safeIndex: items.length > 0 ? Math.max(0, Math.min(currentIndex, items.length - 1)) : 0
    readonly property int currentPage: items.length > 0 ? Math.floor(safeIndex / pageSize) : 0
    readonly property int pageStart: currentPage * pageSize
    readonly property var pageItems: items.slice(pageStart, pageStart + pageSize)
    readonly property var currentItem: (items.length > 0 && safeIndex >= 0 && safeIndex < items.length) ? items[safeIndex] : null
    readonly property string currentItemId: {
        if (!currentItem) return ""
        if (currentItem.id !== undefined && currentItem.id !== null) return String(currentItem.id)
        if (currentItem.key !== undefined && currentItem.key !== null) return String(currentItem.key)
        return ""
    }

    readonly property bool hasMoreDown: currentPage < totalPages - 1
    readonly property bool hasMoreUp: currentPage > 0

    signal itemActivated(var item, int index)
    signal userNavigated(int newIndex, string newItemId)

    onItemsChanged: {
        if (!items || items.length === 0) {
            if (currentIndex !== 0) currentIndex = 0
        } else if (currentIndex >= items.length) {
            currentIndex = items.length - 1
        } else if (currentIndex < 0) {
            currentIndex = 0
        }
    }

    readonly property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                                       ? root.comcastFontBold : "Liberation Sans"

    // Proportions measured 1:1 from the 4:3 Comcast i-Guide reference screenshot
    readonly property real marginX: Math.round(width * ComcastTheme.stageMarginXRatio)
    readonly property real colGap: Math.round(width * 0.016)
    readonly property real pillW: Math.floor((width - marginX * 2 - colGap) / 2)
    readonly property real topPad: Math.round(height * 0.064)
    readonly property real pillH: Math.round(height * 0.130)
    readonly property real rowGap: Math.round(height * 0.029)

    function clampIndex(idx) {
        if (!items || items.length === 0) return 0
        return Math.max(0, Math.min(items.length - 1, idx))
    }

    function indexOfId(itemId) {
        if (!itemId || !items) return -1
        var wanted = String(itemId)
        for (var i = 0; i < items.length; i++) {
            var it = items[i]
            if (!it) continue
            if (it.id !== undefined && it.id !== null && String(it.id) === wanted) return i
            if (it.key !== undefined && it.key !== null && String(it.key) === wanted) return i
        }
        return -1
    }

    function selectById(itemId, fallbackIndex) {
        if (!items || items.length === 0) {
            currentIndex = 0
            return
        }
        var found = indexOfId(itemId)
        if (found >= 0) {
            currentIndex = found
            return
        }
        var fb = (fallbackIndex !== undefined && fallbackIndex !== null) ? fallbackIndex : 0
        currentIndex = clampIndex(fb)
    }

    function _applyUserMove(target) {
        var clamped = clampIndex(target)
        if (clamped !== currentIndex) {
            currentIndex = clamped
            userNavigated(currentIndex, currentItemId)
        }
    }

    function moveLeft() {
        if (!items || items.length === 0) return
        if (safeIndex % 2 === 1) {
            _applyUserMove(safeIndex - 1)
        } else if (safeIndex + 1 < items.length) {
            _applyUserMove(safeIndex + 1)
        }
    }

    function moveRight() {
        if (!items || items.length === 0) return
        if (safeIndex % 2 === 0) {
            if (safeIndex + 1 < items.length) _applyUserMove(safeIndex + 1)
        } else {
            _applyUserMove(safeIndex - 1)
        }
    }

    function moveDown() {
        if (!items || items.length === 0) return
        var col = safeIndex % 2
        var target = safeIndex + 2
        if (target < items.length) {
            _applyUserMove(target)
        } else if (col === 1 && safeIndex + 1 < items.length) {
            // Incomplete last row with only left column
            _applyUserMove(safeIndex + 1)
        } else {
            // Wrap to top of same column (or 0 if only 1 item)
            _applyUserMove(col < items.length ? col : 0)
        }
    }

    function moveUp() {
        if (!items || items.length === 0) return
        var col = safeIndex % 2
        var target = safeIndex - 2
        if (target >= 0) {
            _applyUserMove(target)
        } else {
            // Wrap to bottom of same column (or last item if right col missing)
            var lastRowStart = Math.floor((items.length - 1) / 2) * 2
            var candidate = lastRowStart + col
            _applyUserMove(candidate < items.length ? candidate : items.length - 1)
        }
    }

    function pageDown() {
        if (totalPages <= 1) return
        var nextPage = (currentPage + 1) % totalPages
        _applyUserMove(nextPage * pageSize)
    }

    function pageUp() {
        if (totalPages <= 1) return
        var prevPage = (currentPage - 1 + totalPages) % totalPages
        _applyUserMove(prevPage * pageSize)
    }

    function activateCurrent() {
        if (currentItem) itemActivated(currentItem, safeIndex)
    }

    function handleKey(event) {
        if (event.key === Qt.Key_Left) {
            moveLeft(); event.accepted = true; return true
        } else if (event.key === Qt.Key_Right) {
            moveRight(); event.accepted = true; return true
        } else if (event.key === Qt.Key_Up) {
            moveUp(); event.accepted = true; return true
        } else if (event.key === Qt.Key_Down) {
            moveDown(); event.accepted = true; return true
        } else if (event.key === Qt.Key_PageDown) {
            pageDown(); event.accepted = true; return true
        } else if (event.key === Qt.Key_PageUp) {
            pageUp(); event.accepted = true; return true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            activateCurrent(); event.accepted = true; return true
        }
        return false
    }

    // 2x5 Pill Grid
    Item {
        id: pillsArea
        x: gridRoot.marginX
        y: gridRoot.topPad
        width: gridRoot.width - gridRoot.marginX * 2
        height: gridRoot.rowsPerPage * gridRoot.pillH + (gridRoot.rowsPerPage - 1) * gridRoot.rowGap

        Repeater {
            model: gridRoot.pageItems

            ComcastPill {
                readonly property int absIndex: gridRoot.pageStart + index
                readonly property int colIdx: index % 2
                readonly property int rowIdx: Math.floor(index / 2)

                x: colIdx * (gridRoot.pillW + gridRoot.colGap)
                y: rowIdx * (gridRoot.pillH + gridRoot.rowGap)
                width: gridRoot.pillW
                height: gridRoot.pillH

                text: modelData.label || modelData.title || ""
                secondaryText: modelData.value !== undefined ? String(modelData.value) : ""
                selected: gridRoot.active && (gridRoot.safeIndex === absIndex)
                dimmed: modelData.dimmed === true
                fontPixelSize: Math.max(10, Math.round(gridRoot.pillH * 0.49))
            }
        }
    }

    // Authentic "More ▼ Choices" / "▲ More Choices" / "▲ More ▼ Choices" pagination indicator
    Row {
        id: moreChoicesRow
        visible: gridRoot.totalPages > 1
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: pillsArea.bottom
        anchors.topMargin: Math.max(2, Math.round((gridRoot.height - (pillsArea.y + pillsArea.height) - height) / 2))
        spacing: Math.round(gridRoot.width * 0.014)

        // Up triangle (when on page 2+)
        Canvas {
            visible: gridRoot.hasMoreUp
            width: Math.round(gridRoot.height * 0.068)
            height: Math.round(gridRoot.height * 0.052)
            anchors.verticalCenter: parent.verticalCenter
            onWidthChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width, h = height
                ctx.fillStyle = "#071329"
                ctx.beginPath()
                ctx.moveTo(w * 0.5 + 1, 1)
                ctx.lineTo(w, h)
                ctx.lineTo(1, h)
                ctx.closePath()
                ctx.fill()
                ctx.fillStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.moveTo(w * 0.5, 0)
                ctx.lineTo(w - 1, h - 1)
                ctx.lineTo(0, h - 1)
                ctx.closePath()
                ctx.fill()
            }
        }

        // "More"
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "More"
            color: ComcastTheme.textWhite
            font.family: gridRoot.fontBold
            font.bold: true
            font.pixelSize: Math.max(10, Math.round(gridRoot.height * 0.074))
            style: Text.Raised
            styleColor: ComcastTheme.textShadow
        }

        // Down triangle (when more pages below)
        Canvas {
            visible: gridRoot.hasMoreDown
            width: Math.round(gridRoot.height * 0.068)
            height: Math.round(gridRoot.height * 0.052)
            anchors.verticalCenter: parent.verticalCenter
            onWidthChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width, h = height
                ctx.fillStyle = "#071329"
                ctx.beginPath()
                ctx.moveTo(1, 1)
                ctx.lineTo(w, 1)
                ctx.lineTo(w * 0.5 + 1, h)
                ctx.closePath()
                ctx.fill()
                ctx.fillStyle = "#FFFFFF"
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(w - 1, 0)
                ctx.lineTo(w * 0.5, h - 1)
                ctx.closePath()
                ctx.fill()
            }
        }

        // "Choices"
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Choices"
            color: ComcastTheme.textWhite
            font.family: gridRoot.fontBold
            font.bold: true
            font.pixelSize: Math.max(10, Math.round(gridRoot.height * 0.074))
            style: Text.Raised
            styleColor: ComcastTheme.textShadow
        }
    }
}
