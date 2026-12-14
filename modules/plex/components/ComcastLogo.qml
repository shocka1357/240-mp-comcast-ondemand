import QtQuick

// Custom vector Plex (plex>) / Comcast Classic (red crescent) header logo.
// "Plex Classic" (default) renders bold white lowercase "plex" followed by the
// exact gold Plex chevron polygon from modules/plex/assets/images/logo.svg.
// "Comcast Classic" renders the classic sweeping crimson crescent + "comcast".
Item {
    id: logoRoot

    // "Plex Classic" (default) -> "plex>" | "Comcast Classic" -> "(comcast"
    property string branding: "Plex Classic"
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property bool isPlexBrand: branding !== "Comcast Classic"
    readonly property string wordmarkText: isPlexBrand ? "plex" : "comcast"

    implicitWidth: isPlexBrand
                   ? (wordmark.implicitWidth + Math.round(height * 0.10) + plexChevronCanvas.width)
                   : (height * 3.65)
    implicitHeight: 40

    // Classic sweeping crimson crescent arc (Comcast Classic mode only)
    Canvas {
        id: crescentCanvas
        visible: !logoRoot.isPlexBrand
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: logoRoot.height * 1.14
        height: logoRoot.height * 1.14
        antialiasing: true

        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            // Slender crimson crescent tapering cleanly at ~11 o'clock and ~5 o'clock
            var cxOuter = w * 0.52
            var cyOuter = h * 0.50
            var rOuter  = h * 0.44

            var cxInner = w * 0.59
            var cyInner = h * 0.49
            var rInner  = h * 0.40

            var startAngle = -Math.PI * 0.40
            var endAngle   =  Math.PI * 0.55

            ctx.beginPath()
            ctx.arc(cxOuter, cyOuter, rOuter, startAngle, endAngle, true)
            ctx.arc(cxInner, cyInner, rInner, endAngle - 0.06, startAngle + 0.05, false)
            ctx.closePath()
            ctx.fillStyle = "#C92329"
            ctx.fill()
        }
    }

    readonly property real wordmarkX: logoRoot.isPlexBrand ? 0 : Math.round(logoRoot.height * 0.25)
    readonly property real wordmarkYOffset: logoRoot.isPlexBrand ? -Math.round(logoRoot.height * 0.03) : 0
    readonly property int wordmarkPx: Math.max(10, Math.round(logoRoot.height * (logoRoot.isPlexBrand ? 0.84 : 0.72)))
    readonly property real wordmarkSpacing: -logoRoot.height * (logoRoot.isPlexBrand ? 0.030 : 0.025)

    // Subtle wordmark shadow
    Text {
        x: logoRoot.wordmarkX + Math.max(1, Math.round(logoRoot.height * 0.03))
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: logoRoot.wordmarkYOffset + Math.max(1, Math.round(logoRoot.height * 0.04))
        text: logoRoot.wordmarkText
        color: ComcastTheme.textShadow
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: logoRoot.wordmarkPx
        font.letterSpacing: logoRoot.wordmarkSpacing
    }

    // Wordmark foreground
    Text {
        id: wordmark
        x: logoRoot.wordmarkX
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: logoRoot.wordmarkYOffset
        text: logoRoot.wordmarkText
        color: "#F0F4FA"
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: logoRoot.wordmarkPx
        font.letterSpacing: logoRoot.wordmarkSpacing
    }

    // Signature Plex gold/amber chevron (>) using the exact polygon from modules/plex/assets/images/logo.svg:
    // M256 70H148l108 186-108 186h108l108-186z  (viewBox 148 70 216 372 -> aspect 216:372)
    Canvas {
        id: plexChevronCanvas
        visible: logoRoot.isPlexBrand
        anchors.left: wordmark.right
        anchors.leftMargin: Math.max(2, Math.round(logoRoot.height * 0.07))
        anchors.verticalCenter: wordmark.verticalCenter
        anchors.verticalCenterOffset: Math.round(logoRoot.height * 0.02)
        readonly property real pad: Math.max(2, Math.round(logoRoot.height * 0.06))
        readonly property real glyphH: Math.max(12, Math.round(logoRoot.height * 0.68))
        readonly property real glyphW: Math.max(8, Math.round(glyphH * (216.0 / 372.0)))
        width: glyphW + pad * 2
        height: glyphH + pad * 2
        antialiasing: true

        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var gw = glyphW
            var gh = glyphH
            if (gw <= 0 || gh <= 0) return

            function traceChevron(ox, oy) {
                // Exact normalized vertices of M256 70H148l108 186-108 186h108l108-186z
                ctx.beginPath()
                ctx.moveTo(ox + gw * 0.50, oy + gh * 0.00)
                ctx.lineTo(ox + gw * 0.00, oy + gh * 0.00)
                ctx.lineTo(ox + gw * 0.50, oy + gh * 0.50)
                ctx.lineTo(ox + gw * 0.00, oy + gh * 1.00)
                ctx.lineTo(ox + gw * 0.50, oy + gh * 1.00)
                ctx.lineTo(ox + gw * 1.00, oy + gh * 0.50)
                ctx.closePath()
            }

            var sx = Math.max(1.2, logoRoot.height * 0.032)
            var sy = Math.max(1.5, logoRoot.height * 0.042)

            // Crisp dark drop shadow matching header text
            traceChevron(pad + sx, pad + sy)
            ctx.fillStyle = "#071329"
            ctx.fill()

            // Warm Plex gold/amber body with subtle top sheen
            traceChevron(pad, pad)
            var grad = ctx.createLinearGradient(0, pad, 0, pad + gh)
            grad.addColorStop(0.00, "#F7C644")
            grad.addColorStop(0.28, "#ECAC1A")
            grad.addColorStop(0.65, "#E5A00D")
            grad.addColorStop(1.00, "#CF8B06")
            ctx.fillStyle = grad
            ctx.fill()

            // Crisp top-edge subtle highlight bevel
            ctx.save()
            traceChevron(pad, pad)
            ctx.clip()
            ctx.beginPath()
            ctx.moveTo(pad, pad + 0.75)
            ctx.lineTo(pad + gw * 0.50, pad + 0.75)
            ctx.lineTo(pad + gw, pad + gh * 0.50 + 0.75)
            ctx.strokeStyle = "#FDE084"
            ctx.lineWidth = Math.max(1.0, logoRoot.height * 0.025)
            ctx.stroke()
            ctx.restore()
        }
    }

    Text {
        visible: !logoRoot.isPlexBrand
        anchors.left: wordmark.right
        anchors.leftMargin: Math.max(1, Math.round(logoRoot.height * 0.02))
        anchors.baseline: wordmark.baseline
        text: "\u00AE"
        color: "#A9BDDC"
        font.family: logoRoot.fontBold
        font.pixelSize: Math.max(6, Math.round(logoRoot.height * 0.16))
    }
}
