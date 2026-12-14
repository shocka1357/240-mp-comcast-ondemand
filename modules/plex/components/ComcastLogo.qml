import QtQuick

// Custom vector Comcast / Plex Classic crescent logo matching the classic i-Guide header 1:1.
Item {
    id: logoRoot

    // "Comcast Classic" -> "comcast" | "Plex Classic" -> "plex"
    property string branding: "Comcast Classic"
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property bool isPlexBrand: branding === "Plex Classic"
    readonly property string wordmarkText: isPlexBrand ? "plex" : "comcast"

    implicitWidth: height * (isPlexBrand ? 2.55 : 3.65)
    implicitHeight: 40

    // Sleek, slender sweeping crimson crescent arc around the left of the wordmark
    Canvas {
        id: crescentCanvas
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: logoRoot.height * 1.14
        height: logoRoot.height * 1.14
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            // Slender crescent tapering cleanly at ~11 o'clock and ~5 o'clock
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

    // Subtle wordmark shadow
    Text {
        x: Math.round(logoRoot.height * 0.25) + 1
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 1
        text: logoRoot.wordmarkText
        color: ComcastTheme.textShadow
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: Math.max(10, Math.round(logoRoot.height * 0.72))
        font.letterSpacing: -logoRoot.height * 0.025
    }

    // Wordmark foreground
    Text {
        id: wordmark
        x: Math.round(logoRoot.height * 0.25)
        anchors.verticalCenter: parent.verticalCenter
        text: logoRoot.wordmarkText
        color: "#F0F4FA"
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: Math.max(10, Math.round(logoRoot.height * 0.72))
        font.letterSpacing: -logoRoot.height * 0.025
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
