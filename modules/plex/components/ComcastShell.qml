import QtQuick

// Master Comcast On Demand / i-Guide full-screen chrome shell.
// Matches the 5-zone 4:3 CRT reference layout 1:1 on 4:3 screens, while extending
// the navy header, steel-blue banner, navy body, and steel-blue footer full-bleed
// across 16:9 displays with the interactive 4:3 stage centered (or expanded via setting).
Item {
    id: shellRoot

    // --- Public API ---
    property string sectionTitle: "On Demand"
    property string sectionIcon: "ondemand"    // ondemand | search | movies | tv | hd | kids | folder | settings | guide | user | server | pin | star | studio
    property string infoTitle: ""              // Row 2 warm pale-yellow bold text
    property string infoSubtitle: ""           // Optional compact metadata line (e.g. "PG-13 • 1999 • 2h 16m • HD")
    property string infoDescription: ""        // Rows 3-4 bold white wrapped text
    property string badgeMode: "on_demand"     // "on_demand" -> ON DEMAND | "tv_guide" -> TV GUIDE
    property string pipImageUrl: ""
    property string pipCaptionTitle: ""
    property string pipCaptionSubtitle: ""
    property bool pipShowCaption: false
    property string footerHint: ""             // Override; defaults to teardown-safe root.hints.*
    property string footerRightText: ""        // Optional right-side status (server / user / page count)

    // Exposed stage geometry so child screens size proportionally without hardcoded pixels
    readonly property string headerBranding: (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.headerBranding)
                                             ? moduleRoot.headerBranding : "Comcast Classic"
    readonly property string displayFraming: (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.displayFraming)
                                             ? moduleRoot.displayFraming : "4:3 Classic"
    readonly property bool expandedFraming: displayFraming === "16:9 Expanded"

    readonly property real stageH: height
    readonly property real stageW: expandedFraming ? width : Math.min(width, height * 4.0 / 3.0)
    readonly property real stageX: Math.round((width - stageW) / 2)

    readonly property real headerH: Math.round(stageH * ComcastTheme.headerHeightRatio)
    readonly property real bannerBottomY: Math.round(stageH * ComcastTheme.bannerBottomRatio)
    readonly property real bannerH: bannerBottomY - headerH
    readonly property real footerY: Math.round(stageH * ComcastTheme.footerTopRatio)
    readonly property real footerH: stageH - footerY
    readonly property real bodyY: bannerBottomY
    readonly property real bodyH: footerY - bannerBottomY

    readonly property real leftColW: Math.round(stageW * ComcastTheme.leftColWidthRatio)
    readonly property real pipW: stageW - leftColW
    readonly property real contentMarginX: Math.round(stageW * ComcastTheme.stageMarginXRatio)

    readonly property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                                       ? root.comcastFontBold : "Liberation Sans"
    readonly property string fontRegular: (typeof root !== "undefined" && root.comcastFontRegular)
                                          ? root.comcastFontRegular : "Liberation Sans"
    readonly property string fontNarrow: (typeof root !== "undefined" && root.comcastFontNarrowBold)
                                         ? root.comcastFontNarrowBold : "Liberation Sans Narrow"

    // Default property routes child content straight into the lower main body inside stage
    default property alias contentData: bodyStage.data

    // Live local clock formatted like classic Comcast i-Guide ("2:28pm")
    property string clockText: formatClock()

    function formatClock() {
        var d = new Date()
        var h = d.getHours()
        var m = d.getMinutes()
        var suffix = h >= 12 ? "pm" : "am"
        var h12 = h % 12
        if (h12 === 0) h12 = 12
        return h12 + ":" + (m < 10 ? "0" : "") + m + suffix
    }

    Timer {
        interval: 15000
        repeat: true
        running: true
        onTriggered: shellRoot.clockText = shellRoot.formatClock()
    }

    // =========================================================================
    // FULL-BLEED HORIZONTAL CHROME BANDS (edge-to-edge on 16:9 and 4:3 alike)
    // =========================================================================

    // Band 1: Top Navy Header full-bleed backdrop
    Rectangle {
        x: 0; y: 0
        width: shellRoot.width
        height: shellRoot.headerH
        gradient: Gradient {
            GradientStop { position: 0.0; color: ComcastTheme.headerTop }
            GradientStop { position: 1.0; color: ComcastTheme.headerBottom }
        }
    }

    // Band 2: Middle Metallic Steel-Blue Info Banner full-bleed backdrop
    Rectangle {
        x: 0; y: shellRoot.headerH
        width: shellRoot.width
        height: shellRoot.bannerH
        gradient: Gradient {
            GradientStop { position: 0.00; color: ComcastTheme.bannerStop0 }
            GradientStop { position: 0.08; color: ComcastTheme.bannerStop1 }
            GradientStop { position: 0.54; color: ComcastTheme.bannerStop2 }
            GradientStop { position: 0.90; color: ComcastTheme.bannerStop3 }
            GradientStop { position: 0.96; color: ComcastTheme.bannerStop4 }
            GradientStop { position: 1.00; color: ComcastTheme.bannerStop5 }
        }
    }

    // Top groove + specular highlight between Header and Steel-Blue Info Banner
    Rectangle {
        x: 0; y: shellRoot.headerH - Math.max(1, Math.round(shellRoot.stageH * 0.004))
        width: shellRoot.width
        height: Math.max(1, Math.round(shellRoot.stageH * 0.004))
        color: ComcastTheme.grooveDark
    }
    Rectangle {
        x: 0; y: shellRoot.headerH
        width: shellRoot.width
        height: Math.max(1, Math.round(shellRoot.stageH * 0.003))
        color: ComcastTheme.grooveHighlight
        opacity: 0.85
    }

    // Band 3: Main Lower Navy Body full-bleed backdrop
    Rectangle {
        x: 0; y: shellRoot.bodyY
        width: shellRoot.width
        height: shellRoot.bodyH
        gradient: Gradient {
            GradientStop { position: 0.00; color: ComcastTheme.bodyTop }
            GradientStop { position: 0.52; color: ComcastTheme.bodyMid }
            GradientStop { position: 1.00; color: ComcastTheme.bodyBottom }
        }
    }

    // Crisp horizontal bevel seam beneath Info Banner / PiP into Main Body
    Rectangle {
        x: 0; y: shellRoot.bannerBottomY - Math.max(2, Math.round(shellRoot.stageH * 0.006))
        width: shellRoot.width
        height: Math.max(2, Math.round(shellRoot.stageH * 0.006))
        color: ComcastTheme.grooveDark
    }

    // Band 4: Bottom Metallic Steel-Blue Chrome Footer full-bleed backdrop
    Rectangle {
        x: 0; y: shellRoot.footerY
        width: shellRoot.width
        height: shellRoot.footerH
        gradient: Gradient {
            GradientStop { position: 0.00; color: ComcastTheme.footerTop }
            GradientStop { position: 0.45; color: ComcastTheme.footerMid }
            GradientStop { position: 1.00; color: ComcastTheme.footerBottom }
        }

        // Top dark groove + icy highlight line
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(1, Math.round(shellRoot.stageH * 0.004))
            color: ComcastTheme.grooveDark
        }
        Rectangle {
            y: Math.max(1, Math.round(shellRoot.stageH * 0.004))
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(1, Math.round(shellRoot.stageH * 0.004))
            color: "#98BCEB"
            opacity: 0.85
        }
    }

    // =========================================================================
    // CENTERED 4:3-NATIVE INTERACTIVE STAGE
    // =========================================================================

    Item {
        id: stage
        x: shellRoot.stageX
        y: 0
        width: shellRoot.stageW
        height: shellRoot.stageH

        // ---------------------------------------------------------------------
        // ZONE 1: Top-Left Header Bar (Logo + Clock + Red ON DEMAND / TV GUIDE)
        // ---------------------------------------------------------------------
        Item {
            id: headerZone
            x: 0; y: 0
            width: shellRoot.leftColW
            height: shellRoot.headerH

            // Left: Comcast / Plex Classic crescent wordmark
            ComcastLogo {
                anchors.left: parent.left
                anchors.leftMargin: Math.round(shellRoot.stageW * 0.068)
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: Math.round(shellRoot.stageH * 0.008)
                height: Math.round(shellRoot.stageH * 0.096)
                branding: shellRoot.headerBranding
            }

            // Right: Glossy red beveled ON DEMAND / TV GUIDE square badge
            Item {
                id: redBadge
                anchors.right: parent.right
                anchors.rightMargin: Math.round(shellRoot.stageW * 0.014)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(shellRoot.stageH * 0.018)
                width: Math.round(shellRoot.stageW * 0.098)
                height: Math.round(shellRoot.stageH * 0.104)

                // Drop shadow
                Rectangle {
                    x: Math.max(1, Math.round(parent.height * 0.05))
                    y: Math.max(1, Math.round(parent.height * 0.06))
                    width: parent.width
                    height: parent.height
                    radius: Math.max(2, Math.round(parent.height * 0.08))
                    color: "#80050E1E"
                }

                // Beveled red badge body
                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(2, Math.round(parent.height * 0.08))
                    border.width: Math.max(1, Math.round(parent.height * 0.035))
                    border.color: ComcastTheme.badgeRedBorder
                    gradient: Gradient {
                        GradientStop { position: 0.00; color: ComcastTheme.badgeRedTop }
                        GradientStop { position: 0.55; color: ComcastTheme.badgeRedMid }
                        GradientStop { position: 1.00; color: ComcastTheme.badgeRedBottom }
                    }

                    // Top/left glossy highlight sheen
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 1
                        height: Math.round(parent.height * 0.42)
                        radius: Math.max(1, parent.radius - 1)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#58FF9A95" }
                            GradientStop { position: 1.0; color: "#00FF9A95" }
                        }
                    }

                    // Stacked badge typography
                    Column {
                        anchors.centerIn: parent
                        spacing: -Math.max(1, Math.round(parent.height * 0.06))

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: shellRoot.badgeMode === "tv_guide" ? "TV" : "ON"
                            color: ComcastTheme.textWhite
                            font.family: shellRoot.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(10, Math.round(redBadge.height * (shellRoot.badgeMode === "tv_guide" ? 0.52 : 0.46)))
                            style: Text.Raised
                            styleColor: "#7A0A08"
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: shellRoot.badgeMode === "tv_guide" ? "GUIDE" : "DEMAND"
                            color: ComcastTheme.textWhite
                            font.family: shellRoot.fontNarrow
                            font.bold: true
                            font.pixelSize: Math.max(8, Math.round(redBadge.height * (shellRoot.badgeMode === "tv_guide" ? 0.34 : 0.29)))
                            font.letterSpacing: shellRoot.badgeMode === "tv_guide" ? 0.4 : 0.2
                            style: Text.Raised
                            styleColor: "#7A0A08"
                        }
                    }
                }
            }

            // Live local clock directly beside the red badge
            Item {
                anchors.right: redBadge.left
                anchors.rightMargin: Math.round(shellRoot.stageW * 0.012)
                anchors.bottom: redBadge.bottom
                anchors.bottomMargin: Math.round(shellRoot.stageH * 0.004)
                width: clockFg.implicitWidth
                height: clockFg.implicitHeight

                Text {
                    x: Math.max(1, Math.round(shellRoot.stageH * 0.003))
                    y: Math.max(1, Math.round(shellRoot.stageH * 0.004))
                    text: shellRoot.clockText
                    color: ComcastTheme.textShadow
                    font.family: shellRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shellRoot.stageH * 0.040))
                }
                Text {
                    id: clockFg
                    text: shellRoot.clockText
                    color: ComcastTheme.textWhite
                    font.family: shellRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shellRoot.stageH * 0.040))
                }
            }
        }

        // ---------------------------------------------------------------------
        // ZONE 2: Middle-Left Metallic Steel-Blue Info Banner
        // ---------------------------------------------------------------------
        Item {
            id: infoBannerZone
            x: 0
            y: shellRoot.headerH
            width: shellRoot.leftColW
            height: shellRoot.bannerH

            // Row 1: Centered section icon + bold white section/breadcrumb title
            Row {
                id: sectionHeaderRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Math.round(shellRoot.stageH * 0.010)
                spacing: Math.round(shellRoot.stageW * 0.010)

                // Crisp vector section icon matching the classic magnifying glass / category glyphs
                Canvas {
                    id: secIconCanvas
                    width: Math.round(shellRoot.stageH * 0.038)
                    height: Math.round(shellRoot.stageH * 0.038)
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: true
                    property string iconName: shellRoot.sectionIcon
                    onIconNameChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var w = width, h = height
                        if (w <= 0 || h <= 0) return

                        function drawGlyph(strokeColor, fillColor, ox, oy) {
                            ctx.save()
                            ctx.translate(ox, oy)
                            ctx.strokeStyle = strokeColor
                            ctx.fillStyle = fillColor
                            ctx.lineWidth = Math.max(1.8, w * 0.13)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            var name = secIconCanvas.iconName
                            if (name === "search") {
                                ctx.beginPath()
                                ctx.arc(w * 0.40, h * 0.40, w * 0.27, 0, Math.PI * 2)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(w * 0.60, h * 0.60)
                                ctx.lineTo(w * 0.86, h * 0.86)
                                ctx.stroke()
                            } else if (name === "movies") {
                                ctx.strokeRect(w * 0.14, h * 0.18, w * 0.72, h * 0.64)
                                ctx.beginPath()
                                ctx.moveTo(w * 0.30, h * 0.18); ctx.lineTo(w * 0.30, h * 0.82)
                                ctx.moveTo(w * 0.70, h * 0.18); ctx.lineTo(w * 0.70, h * 0.82)
                                ctx.moveTo(w * 0.14, h * 0.50); ctx.lineTo(w * 0.86, h * 0.50)
                                ctx.stroke()
                            } else if (name === "tv" || name === "guide") {
                                ctx.strokeRect(w * 0.12, h * 0.24, w * 0.76, h * 0.56)
                                ctx.beginPath()
                                ctx.moveTo(w * 0.34, h * 0.08); ctx.lineTo(w * 0.50, h * 0.24)
                                ctx.moveTo(w * 0.66, h * 0.08); ctx.lineTo(w * 0.50, h * 0.24)
                                ctx.stroke()
                            } else if (name === "settings") {
                                ctx.beginPath()
                                ctx.arc(w * 0.50, h * 0.50, w * 0.22, 0, Math.PI * 2)
                                ctx.stroke()
                                for (var i = 0; i < 6; i++) {
                                    var a = i * Math.PI / 3
                                    ctx.beginPath()
                                    ctx.moveTo(w * 0.50 + Math.cos(a) * w * 0.24, h * 0.50 + Math.sin(a) * h * 0.24)
                                    ctx.lineTo(w * 0.50 + Math.cos(a) * w * 0.40, h * 0.50 + Math.sin(a) * h * 0.40)
                                    ctx.stroke()
                                }
                            } else if (name === "user") {
                                ctx.beginPath()
                                ctx.arc(w * 0.50, h * 0.32, w * 0.18, 0, Math.PI * 2)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.arc(w * 0.50, h * 0.90, w * 0.34, Math.PI * 1.15, Math.PI * 1.85)
                                ctx.stroke()
                            } else if (name === "folder") {
                                ctx.beginPath()
                                ctx.moveTo(w * 0.12, h * 0.24)
                                ctx.lineTo(w * 0.42, h * 0.24)
                                ctx.lineTo(w * 0.52, h * 0.34)
                                ctx.lineTo(w * 0.88, h * 0.34)
                                ctx.lineTo(w * 0.88, h * 0.80)
                                ctx.lineTo(w * 0.12, h * 0.80)
                                ctx.closePath()
                                ctx.stroke()
                            } else if (name === "star" || name === "kids") {
                                ctx.beginPath()
                                for (var s = 0; s < 5; s++) {
                                    var ang = -Math.PI / 2 + s * 2 * Math.PI / 5
                                    var ang2 = ang + Math.PI / 5
                                    var px = w * 0.50 + Math.cos(ang) * w * 0.38
                                    var py = h * 0.52 + Math.sin(ang) * h * 0.38
                                    var ix = w * 0.50 + Math.cos(ang2) * w * 0.17
                                    var iy = h * 0.52 + Math.sin(ang2) * h * 0.17
                                    if (s === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                                    ctx.lineTo(ix, iy)
                                }
                                ctx.closePath()
                                ctx.fill()
                            } else {
                                // Default On Demand play-circle emblem
                                ctx.beginPath()
                                ctx.arc(w * 0.50, h * 0.50, w * 0.36, 0, Math.PI * 2)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(w * 0.42, h * 0.33)
                                ctx.lineTo(w * 0.68, h * 0.50)
                                ctx.lineTo(w * 0.42, h * 0.67)
                                ctx.closePath()
                                ctx.fill()
                            }
                            ctx.restore()
                        }

                        drawGlyph("#071329", "#071329", Math.max(1, w * 0.06), Math.max(1, h * 0.07))
                        drawGlyph("#FFFFFF", "#FFFFFF", 0, 0)
                    }
                }

                Item {
                    width: Math.min(secTitleFg.implicitWidth, infoBannerZone.width * 0.78)
                    height: secTitleFg.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        x: Math.max(1, Math.round(shellRoot.stageH * 0.003))
                        y: Math.max(1, Math.round(shellRoot.stageH * 0.004))
                        width: parent.width
                        text: shellRoot.sectionTitle
                        color: ComcastTheme.textShadow
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(shellRoot.stageH * 0.039))
                        elide: Text.ElideRight
                    }
                    Text {
                        id: secTitleFg
                        width: parent.width
                        text: shellRoot.sectionTitle
                        color: ComcastTheme.textWhite
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(shellRoot.stageH * 0.039))
                        elide: Text.ElideRight
                    }
                }
            }

            // Row 2: Small list/guide icon + warm pale-yellow bold focused title
            Row {
                id: focusedTitleRow
                anchors.left: parent.left
                anchors.leftMargin: shellRoot.contentMarginX
                anchors.right: parent.right
                anchors.rightMargin: Math.round(shellRoot.stageW * 0.022)
                anchors.top: sectionHeaderRow.bottom
                anchors.topMargin: Math.round(shellRoot.stageH * 0.006)
                spacing: Math.round(shellRoot.stageW * 0.012)
                visible: shellRoot.infoTitle !== ""

                // Classic 4-row mini grid icon (matches reference screenshot beside "Search TV & On Demand")
                Canvas {
                    width: Math.round(shellRoot.stageH * 0.040)
                    height: Math.round(shellRoot.stageH * 0.032)
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: false
                    onWidthChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var w = width, h = height
                        if (w <= 0 || h <= 0) return
                        var rowH = Math.max(1, Math.floor(h / 7))
                        ctx.fillStyle = "#071329"
                        for (var r = 0; r < 4; r++) {
                            var ry = Math.round(r * h * 0.25) + 1
                            ctx.fillRect(1, ry, Math.round(w * 0.28), rowH)
                            ctx.fillRect(Math.round(w * 0.38) + 1, ry, Math.round(w * 0.58), rowH)
                        }
                        ctx.fillStyle = "#E8F1FD"
                        for (var r2 = 0; r2 < 4; r2++) {
                            var ry2 = Math.round(r2 * h * 0.25)
                            ctx.fillRect(0, ry2, Math.round(w * 0.28), rowH)
                            ctx.fillRect(Math.round(w * 0.38), ry2, Math.round(w * 0.58), rowH)
                        }
                    }
                }

                Item {
                    width: parent.width - Math.round(shellRoot.stageH * 0.040) - parent.spacing
                    height: infoTitleFg.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        x: Math.max(1, Math.round(shellRoot.stageH * 0.003))
                        y: Math.max(1, Math.round(shellRoot.stageH * 0.004))
                        width: parent.width
                        text: shellRoot.infoTitle
                        color: ComcastTheme.textShadow
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(shellRoot.stageH * 0.036))
                        elide: Text.ElideRight
                    }
                    Text {
                        id: infoTitleFg
                        width: parent.width
                        text: shellRoot.infoTitle
                        color: ComcastTheme.textYellow
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(shellRoot.stageH * 0.036))
                        elide: Text.ElideRight
                    }
                }
            }

            // Rows 3-4: Optional compact metadata + wrapped white description/synopsis
            Column {
                anchors.left: parent.left
                anchors.leftMargin: shellRoot.contentMarginX
                anchors.right: parent.right
                anchors.rightMargin: Math.round(shellRoot.stageW * 0.022)
                anchors.top: focusedTitleRow.visible ? focusedTitleRow.bottom : sectionHeaderRow.bottom
                anchors.topMargin: Math.round(shellRoot.stageH * 0.004)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(shellRoot.stageH * 0.012)
                spacing: Math.max(1, Math.round(shellRoot.stageH * 0.003))
                clip: true

                Text {
                    id: infoSubText
                    visible: shellRoot.infoSubtitle !== ""
                    width: parent.width
                    text: shellRoot.infoSubtitle
                    color: "#E4F0FF"
                    font.family: shellRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(shellRoot.stageH * 0.025))
                    elide: Text.ElideRight
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }

                Item {
                    visible: shellRoot.infoDescription !== ""
                    width: parent.width
                    height: Math.max(0, parent.height - (infoSubText.visible ? (infoSubText.implicitHeight + parent.spacing) : 0))
                    clip: true

                    readonly property real descPx: Math.max(9, Math.round(shellRoot.stageH * (shellRoot.infoSubtitle !== "" ? 0.026 : 0.032)))

                    Text {
                        x: Math.max(1, Math.round(shellRoot.stageH * 0.0025))
                        y: Math.max(1, Math.round(shellRoot.stageH * 0.003))
                        width: parent.width
                        text: shellRoot.infoDescription
                        color: ComcastTheme.textShadow
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: parent.descPx
                        lineHeight: 1.08
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: shellRoot.infoDescription
                        color: ComcastTheme.textWhite
                        font.family: shellRoot.fontBold
                        font.bold: true
                        font.pixelSize: parent.descPx
                        lineHeight: 1.08
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // ZONE 3: Top-Right Picture-in-Picture Preview Window
        // ---------------------------------------------------------------------
        ComcastPipPreview {
            id: pipWindow
            x: shellRoot.leftColW
            y: 0
            width: shellRoot.pipW
            height: shellRoot.bannerBottomY
            imageUrl: shellRoot.pipImageUrl
            captionTitle: shellRoot.pipCaptionTitle
            captionSubtitle: shellRoot.pipCaptionSubtitle
            showCaption: shellRoot.pipShowCaption
            showRightBezel: shellRoot.stageX > 0
        }

        // ---------------------------------------------------------------------
        // ZONE 4: Main Lower Body Stage (pills, lists, search keypad, auth)
        // ---------------------------------------------------------------------
        Item {
            id: bodyStage
            x: 0
            y: shellRoot.bodyY
            width: shellRoot.stageW
            height: shellRoot.bodyH
            clip: true
        }

        // ---------------------------------------------------------------------
        // ZONE 5: Bottom Steel-Blue Chrome Footer Bar (teardown-safe root.hints.*)
        // ---------------------------------------------------------------------
        Item {
            id: footerStage
            x: shellRoot.contentMarginX
            y: shellRoot.footerY
            width: shellRoot.stageW - shellRoot.contentMarginX * 2
            height: shellRoot.footerH

            Text {
                id: footerLeftLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: Math.round(shellRoot.stageH * 0.002)
                text: shellRoot.footerHint !== ""
                      ? shellRoot.footerHint
                      : ((root.hints.select || "[ENTER]") + " Select   "
                         + (root.hints.navigate || "[ARROWS]") + " Move   "
                         + (root.hints.back || "[ESC]") + " Back")
                color: "#F3F8FF"
                font.family: shellRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(9, Math.round(shellRoot.stageH * 0.028))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            Text {
                visible: shellRoot.footerRightText !== ""
                anchors.right: parent.right
                anchors.left: footerLeftLabel.right
                anchors.leftMargin: Math.round(shellRoot.stageW * 0.02)
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: Math.round(shellRoot.stageH * 0.002)
                horizontalAlignment: Text.AlignRight
                text: shellRoot.footerRightText
                color: ComcastTheme.textYellow
                font.family: shellRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(9, Math.round(shellRoot.stageH * 0.028))
                elide: Text.ElideRight
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }
        }
    }
}
