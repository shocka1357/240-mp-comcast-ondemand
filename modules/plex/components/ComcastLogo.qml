import QtQuick

// Custom vector Plex / Comcast Classic red-crescent logo matching the classic i-Guide header 1:1.
Item {
    id: logoRoot

    // "Plex Classic" (default) -> "plex" | "Comcast Classic" -> "comcast"
    property string branding: "Plex Classic"
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property bool isPlexBrand: branding !== "Comcast Classic"
    readonly property string wordmarkText: isPlexBrand ? "plex" : "comcast"

    implicitWidth: height * (isPlexBrand ? 2.55 : 3.65)
    implicitHeight: 40

    // Sleek, slender sweeping crimson crescent arc cradling the left of the wordmark
    Canvas {
        id: crescentCanvas
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: logoRoot.height * (logoRoot.isPlexBrand ? 1.24 : 1.14)
        height: logoRoot.height * (logoRoot.isPlexBrand ? 1.24 : 1.14)
        antialiasing: true

        property bool plexMode: logoRoot.isPlexBrand
        onPlexModeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            // Slender crimson crescent tapering cleanly at ~11 o'clock and ~5 o'clock.
            // In Plex mode the arc is scaled slightly taller so the left stem and
            // descender of lowercase "p" sit cleanly inside the sweep with zero overlap.
            var cxOuter = w * (plexMode ? 0.50 : 0.52)
            var cyOuter = h * (plexMode ? 0.51 : 0.50)
            var rOuter  = h * (plexMode ? 0.45 : 0.44)

            var cxInner = w * (plexMode ? 0.575 : 0.59)
            var cyInner = h * (plexMode ? 0.50 : 0.49)
            var rInner  = h * (plexMode ? 0.41 : 0.40)

            var startAngle = -Math.PI * (plexMode ? 0.36 : 0.40)
            var endAngle   =  Math.PI * (plexMode ? 0.52 : 0.55)

            ctx.beginPath()
            ctx.arc(cxOuter, cyOuter, rOuter, startAngle, endAngle, true)
            ctx.arc(cxInner, cyInner, rInner, endAngle - 0.06, startAngle + 0.05, false)
            ctx.closePath()
            ctx.fillStyle = "#C92329"
            ctx.fill()
        }
    }

    readonly property real wordmarkX: Math.round(logoRoot.height * (logoRoot.isPlexBrand ? 0.30 : 0.25))
    readonly property real wordmarkYOffset: logoRoot.isPlexBrand ? -Math.round(logoRoot.height * 0.04) : 0
    readonly property int wordmarkPx: Math.max(10, Math.round(logoRoot.height * (logoRoot.isPlexBrand ? 0.78 : 0.72)))
    readonly property real wordmarkSpacing: -logoRoot.height * (logoRoot.isPlexBrand ? 0.032 : 0.025)

    // Subtle wordmark shadow
    Text {
        x: logoRoot.wordmarkX + 1
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: logoRoot.wordmarkYOffset + 1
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
