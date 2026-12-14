import QtQuick

// Custom vector header logo supporting three authentic branding modes:
// - "Plex Classic" (default): bold white lowercase "plex" + gold Plex chevron (>)
// - "Comcast Classic": classic sweeping crimson crescent + "comcast"
// - "YouTube Classic" (active inside YouTube): retro 2005-2011 "You[Tube]" CRT badge logo
Item {
    id: logoRoot

    // "Plex Classic" (default) | "Comcast Classic" | "YouTube Classic"
    property string branding: "Plex Classic"
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"
    property string fontNarrow: (typeof root !== "undefined" && root.comcastFontNarrowBold)
                                ? root.comcastFontNarrowBold : "Liberation Sans Narrow"

    readonly property bool isYouTubeBrand: branding === "YouTube Classic"
    readonly property bool isComcastBrand: branding === "Comcast Classic"
    readonly property bool isPlexBrand: !isYouTubeBrand && !isComcastBrand
    readonly property string wordmarkText: isComcastBrand ? "comcast" : "plex"

    implicitWidth: isYouTubeBrand
                   ? ytRow.implicitWidth
                   : (isPlexBrand
                      ? (wordmark.implicitWidth + Math.round(height * 0.10) + plexChevronCanvas.width)
                      : (height * 3.65))
    implicitHeight: 40

    // =========================================================================
    // MODE 1: COMCAST CLASSIC (crimson crescent + "comcast")
    // =========================================================================
    Canvas {
        id: crescentCanvas
        visible: logoRoot.isComcastBrand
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

    // =========================================================================
    // MODE 1 & 2 SHARED WORDMARK ("plex" or "comcast")
    // =========================================================================
    readonly property real wordmarkX: logoRoot.isPlexBrand ? 0 : Math.round(logoRoot.height * 0.25)
    readonly property real wordmarkYOffset: logoRoot.isPlexBrand ? -Math.round(logoRoot.height * 0.03) : 0
    readonly property int wordmarkPx: Math.max(10, Math.round(logoRoot.height * (logoRoot.isPlexBrand ? 0.84 : 0.72)))
    readonly property real wordmarkSpacing: -logoRoot.height * (logoRoot.isPlexBrand ? 0.030 : 0.025)

    // Subtle wordmark shadow
    Text {
        visible: !logoRoot.isYouTubeBrand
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
        visible: !logoRoot.isYouTubeBrand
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

    // =========================================================================
    // MODE 2: PLEX CLASSIC GOLD CHEVRON (exact polygon from logo.svg)
    // M256 70H148l108 186-108 186h108l108-186z  (viewBox 148 70 216 372 -> 216:372)
    // =========================================================================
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
        visible: logoRoot.isComcastBrand
        anchors.left: wordmark.right
        anchors.leftMargin: Math.max(1, Math.round(logoRoot.height * 0.02))
        anchors.baseline: wordmark.baseline
        text: "\u00AE"
        color: "#A9BDDC"
        font.family: logoRoot.fontBold
        font.pixelSize: Math.max(6, Math.round(logoRoot.height * 0.16))
    }

    // =========================================================================
    // MODE 3: RETRO 2005-2011 YOUTUBE CLASSIC ("You[Tube]")
    // Condensed bold white "You" + glossy red CRT-screen squircle containing "Tube"
    // =========================================================================
    Row {
        id: ytRow
        visible: logoRoot.isYouTubeBrand
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.max(3, Math.round(logoRoot.height * 0.08))

        readonly property int ytFontPx: Math.max(11, Math.round(logoRoot.height * 0.78))

        // "You" with crisp dark drop shadow matching the header bar
        Item {
            width: ytYouFg.implicitWidth
            height: logoRoot.height
            anchors.verticalCenter: parent.verticalCenter

            Text {
                x: Math.max(1, Math.round(logoRoot.height * 0.03))
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: Math.max(1, Math.round(logoRoot.height * 0.04))
                text: "You"
                color: ComcastTheme.textShadow
                font.family: logoRoot.fontNarrow
                font.bold: true
                font.pixelSize: ytRow.ytFontPx
                font.letterSpacing: -logoRoot.height * 0.020
            }
            Text {
                id: ytYouFg
                anchors.verticalCenter: parent.verticalCenter
                text: "You"
                color: "#F4F8FF"
                font.family: logoRoot.fontNarrow
                font.bold: true
                font.pixelSize: ytRow.ytFontPx
                font.letterSpacing: -logoRoot.height * 0.020
            }
        }

        // "[Tube]" glossy red 2005-2011 CRT-screen squircle
        Item {
            id: ytTubeBox
            readonly property real pad: Math.max(2, Math.round(logoRoot.height * 0.06))
            readonly property real boxW: Math.round(ytTubeFg.implicitWidth + logoRoot.height * 0.36)
            readonly property real boxH: Math.round(logoRoot.height * 0.90)
            width: boxW + pad * 2
            height: boxH + pad * 2
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: ytSquircleCanvas
                anchors.fill: parent
                antialiasing: true

                onVisibleChanged: if (visible) requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var bw = ytTubeBox.boxW
                    var bh = ytTubeBox.boxH
                    var p = ytTubeBox.pad
                    if (bw <= 0 || bh <= 0) return

                    // Retro 2005-2011 CRT screen squircle path (generous corner radius + subtle CRT bow)
                    function traceTube(ox, oy) {
                        var r = bh * 0.27
                        var bowY = bh * 0.032
                        var bowX = bw * 0.018
                        ctx.beginPath()
                        ctx.moveTo(ox + r, oy)
                        ctx.quadraticCurveTo(ox + bw * 0.5, oy - bowY, ox + bw - r, oy)
                        ctx.quadraticCurveTo(ox + bw, oy, ox + bw, oy + r)
                        ctx.quadraticCurveTo(ox + bw + bowX, oy + bh * 0.5, ox + bw, oy + bh - r)
                        ctx.quadraticCurveTo(ox + bw, oy + bh, ox + bw - r, oy + bh)
                        ctx.quadraticCurveTo(ox + bw * 0.5, oy + bh + bowY, ox + r, oy + bh)
                        ctx.quadraticCurveTo(ox, oy + bh, ox, oy + bh - r)
                        ctx.quadraticCurveTo(ox - bowX, oy + bh * 0.5, ox, oy + r)
                        ctx.quadraticCurveTo(ox, oy, ox + r, oy)
                        ctx.closePath()
                    }

                    var sx = Math.max(1.5, logoRoot.height * 0.04)
                    var sy = Math.max(1.8, logoRoot.height * 0.05)

                    // Crisp dark drop shadow
                    traceTube(p + sx, p + sy)
                    ctx.fillStyle = "#90050E1E"
                    ctx.fill()

                    // Iconic 2005-2011 glossy crimson vertical gradient
                    traceTube(p, p)
                    var bodyGrad = ctx.createLinearGradient(0, p, 0, p + bh)
                    bodyGrad.addColorStop(0.00, "#E82A24")
                    bodyGrad.addColorStop(0.46, "#C71A19")
                    bodyGrad.addColorStop(1.00, "#A61013")
                    ctx.fillStyle = bodyGrad
                    ctx.fill()

                    // Clipped glossy Web 2.0 top half-sheen + subtle #F27B76 top rim highlight
                    ctx.save()
                    traceTube(p, p)
                    ctx.clip()

                    var sheenGrad = ctx.createLinearGradient(0, p, 0, p + bh * 0.52)
                    sheenGrad.addColorStop(0.00, "rgba(255, 255, 255, 0.30)")
                    sheenGrad.addColorStop(0.65, "rgba(255, 255, 255, 0.10)")
                    sheenGrad.addColorStop(1.00, "rgba(255, 255, 255, 0.00)")
                    ctx.beginPath()
                    ctx.moveTo(p - 2, p - 2)
                    ctx.lineTo(p + bw + 2, p - 2)
                    ctx.lineTo(p + bw + 2, p + bh * 0.44)
                    ctx.quadraticCurveTo(p + bw * 0.5, p + bh * 0.54, p - 2, p + bh * 0.44)
                    ctx.closePath()
                    ctx.fillStyle = sheenGrad
                    ctx.fill()

                    // Subtle top rim highlight (#F27B76)
                    traceTube(p, p)
                    ctx.strokeStyle = "#F27B76"
                    ctx.lineWidth = Math.max(1.0, logoRoot.height * 0.03)
                    ctx.stroke()

                    // Darker lower rim depth
                    ctx.beginPath()
                    ctx.moveTo(p, p + bh)
                    ctx.quadraticCurveTo(p + bw * 0.5, p + bh + bh * 0.032, p + bw, p + bh)
                    ctx.strokeStyle = "#7D0A0E"
                    ctx.lineWidth = Math.max(1.2, logoRoot.height * 0.035)
                    ctx.stroke()

                    ctx.restore()
                }
            }

            // "Tube" dark shadow inside squircle
            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Math.max(1, Math.round(logoRoot.height * 0.02))
                anchors.verticalCenterOffset: Math.max(1, Math.round(logoRoot.height * 0.03))
                text: "Tube"
                color: "#69080B"
                font.family: logoRoot.fontNarrow
                font.bold: true
                font.pixelSize: ytRow.ytFontPx
                font.letterSpacing: -logoRoot.height * 0.018
            }

            // "Tube" crisp white foreground
            Text {
                id: ytTubeFg
                anchors.centerIn: parent
                text: "Tube"
                color: "#FFFFFF"
                font.family: logoRoot.fontNarrow
                font.bold: true
                font.pixelSize: ytRow.ytFontPx
                font.letterSpacing: -logoRoot.height * 0.018
            }
        }
    }
}
