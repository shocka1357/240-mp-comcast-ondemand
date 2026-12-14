import QtQuick

// Custom vector Comcast / Plex Classic crescent logo matching the classic i-Guide header.
Item {
    id: logoRoot

    // "Comcast Classic" -> "comcast" | "Plex Classic" -> "plex"
    property string branding: "Comcast Classic"
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property bool isPlexBrand: branding === "Plex Classic"
    readonly property string wordmarkText: isPlexBrand ? "plex" : "comcast"

    implicitWidth: height * (isPlexBrand ? 2.55 : 3.65)
    implicitHeight: 42

    // Sweeping red crescent arc around the left of the wordmark
    Canvas {
        id: crescentCanvas
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: logoRoot.height * 1.12
        height: logoRoot.height * 1.12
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

            // Crescent drawn as two offset arcs producing authentic tapered tips
            // curving around the left side of the first letter (~11 o'clock to ~5 o'clock).
            var cxOuter = w * 0.55
            var cyOuter = h * 0.50
            var rOuter  = h * 0.45

            var cxInner = w * 0.64
            var cyInner = h * 0.48
            var rInner  = h * 0.37

            var startAngle = -Math.PI * 0.42
            var endAngle   =  Math.PI * 0.54

            // Subtle dark drop shadow behind crescent
            ctx.save()
            ctx.translate(w * 0.025, h * 0.03)
            ctx.beginPath()
            ctx.arc(cxOuter, cyOuter, rOuter, startAngle, endAngle, true)
            ctx.arc(cxInner, cyInner, rInner, endAngle - 0.10, startAngle + 0.08, false)
            ctx.closePath()
            ctx.fillStyle = "rgba(7, 19, 41, 0.72)"
            ctx.fill()
            ctx.restore()

            // Rich crimson metallic crescent gradient
            var grad = ctx.createLinearGradient(0, 0, w * 0.7, h)
            grad.addColorStop(0.0, "#F03830")
            grad.addColorStop(0.45, "#D9231E")
            grad.addColorStop(1.0, "#A41412")

            ctx.beginPath()
            ctx.arc(cxOuter, cyOuter, rOuter, startAngle, endAngle, true)
            ctx.arc(cxInner, cyInner, rInner, endAngle - 0.10, startAngle + 0.08, false)
            ctx.closePath()
            ctx.fillStyle = grad
            ctx.fill()
        }
    }

    // Wordmark drop shadow
    Text {
        x: Math.round(logoRoot.height * 0.27) + Math.max(1, Math.round(logoRoot.height * 0.04))
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: Math.max(1, Math.round(logoRoot.height * 0.035))
        text: logoRoot.wordmarkText
        color: ComcastTheme.textShadow
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: Math.max(10, Math.round(logoRoot.height * 0.74))
        font.letterSpacing: -logoRoot.height * 0.025
    }

    // Wordmark foreground
    Text {
        id: wordmark
        x: Math.round(logoRoot.height * 0.27)
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Math.round(logoRoot.height * 0.01)
        text: logoRoot.wordmarkText
        color: ComcastTheme.textWhite
        font.family: logoRoot.fontBold
        font.bold: true
        font.pixelSize: Math.max(10, Math.round(logoRoot.height * 0.74))
        font.letterSpacing: -logoRoot.height * 0.025
    }

    // Tiny subtle trademark dot/symbol on Comcast Classic
    Text {
        visible: !logoRoot.isPlexBrand
        anchors.left: wordmark.right
        anchors.leftMargin: Math.max(1, Math.round(logoRoot.height * 0.02))
        anchors.baseline: wordmark.baseline
        text: "\u00AE"
        color: "#C2D4EE"
        font.family: logoRoot.fontBold
        font.pixelSize: Math.max(6, Math.round(logoRoot.height * 0.18))
    }
}
