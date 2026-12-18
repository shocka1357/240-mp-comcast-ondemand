import QtQuick

// Top-right Picture-in-Picture preview window matching the classic Comcast i-Guide.
// Always shows a crisp fallback promo graphic when artwork is empty or fails to load.
Item {
    id: pipRoot

    property string imageUrl: ""
    property string captionTitle: ""
    property string captionSubtitle: ""
    property bool showCaption: false
    property bool showRightBezel: false
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property url fallbackSource: Qt.resolvedUrl("../assets/images/ondemand-promo.svg")
    readonly property real bezelW: Math.max(2, Math.round(height * 0.016))

    // Double-buffered artwork state so switching options never drops opacity to
    // reveal the fallback promo graphic while the next artwork is loading.
    property int _activeSlot: -1        // -1 = fallback only, 0 = liveImgA on top, 1 = liveImgB on top
    property string _displayedUrl: ""
    property string _pendingUrl: ""
    property bool _hasDisplayedArtwork: false

    function _slotImage(slot) {
        return slot === 0 ? liveImgA : liveImgB
    }

    function _slotAnim(slot) {
        return slot === 0 ? fadeInA : fadeInB
    }

    function _promoteSlot(slot, url) {
        var prevSlot = _activeSlot
        if (prevSlot >= 0 && prevSlot !== slot) {
            var prevImg = _slotImage(prevSlot)
            var prevAnim = _slotAnim(prevSlot)
            prevAnim.stop()
            prevImg.opacity = 1.0
            prevImg.z = 1
        }

        var nextImg = _slotImage(slot)
        var nextAnim = _slotAnim(slot)
        nextAnim.stop()
        nextImg.z = 2
        _activeSlot = slot
        _displayedUrl = url
        _pendingUrl = ""

        if (prevSlot >= 0 && prevSlot !== slot) {
            nextImg.opacity = 0.0
            nextAnim.restart()
        } else {
            // Cold load from fallback: fade smoothly over fallback, then hide fallback once opaque
            nextImg.opacity = 0.0
            nextAnim.restart()
        }
    }

    function _requestUrl(url) {
        if (!liveImgA || !liveImgB) return
        var nextUrl = url ? String(url) : ""
        if (nextUrl === "") {
            fadeInA.stop()
            fadeInB.stop()
            _activeSlot = -1
            _displayedUrl = ""
            _pendingUrl = ""
            _hasDisplayedArtwork = false
            liveImgA.requestedUrl = ""
            liveImgA.source = ""
            liveImgA.opacity = 0.0
            liveImgA.z = 1
            liveImgB.requestedUrl = ""
            liveImgB.source = ""
            liveImgB.opacity = 0.0
            liveImgB.z = 1
            return
        }

        if (_activeSlot >= 0 && nextUrl === _displayedUrl) {
            _pendingUrl = ""
            return
        }

        if (_pendingUrl !== "" && nextUrl === _pendingUrl) {
            return
        }

        // Ensure the currently displayed front layer is 100% opaque before touching
        // the back buffer, so neither fallback nor bezel ever peeks through on rapid moves.
        if (_activeSlot >= 0) {
            var frontImg = _slotImage(_activeSlot)
            var frontAnim = _slotAnim(_activeSlot)
            frontAnim.stop()
            frontImg.opacity = 1.0
            frontImg.z = 2
            _hasDisplayedArtwork = true
        }

        var backSlot = (_activeSlot === 0) ? 1 : 0
        var backImg = _slotImage(backSlot)
        var backAnim = _slotAnim(backSlot)
        backAnim.stop()
        backImg.z = 1
        backImg.opacity = 0.0
        _pendingUrl = nextUrl

        if (backImg.requestedUrl === nextUrl && backImg.status === Image.Ready) {
            _promoteSlot(backSlot, nextUrl)
            return
        }

        backImg.requestedUrl = nextUrl
        backImg.source = nextUrl
        if (backImg.status === Image.Ready && backImg.requestedUrl === _pendingUrl) {
            _promoteSlot(backSlot, nextUrl)
        }
    }

    onImageUrlChanged: _requestUrl(imageUrl)
    Component.onCompleted: _requestUrl(imageUrl)

    // Recessed dark bezel container
    Rectangle {
        anchors.fill: parent
        color: ComcastTheme.pipBezel
    }

    // Inner artwork frame
    Item {
        id: frameArea
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: pipRoot.bezelW
        anchors.bottomMargin: pipRoot.bezelW
        anchors.rightMargin: pipRoot.showRightBezel ? pipRoot.bezelW : 0
        clip: true

        // Retro On Demand fallback promo — only visible when no live artwork is
        // displayed (no URL or initial cold load before the first image is ready).
        Image {
            id: fallbackImg
            z: 0
            anchors.fill: parent
            visible: !pipRoot._hasDisplayedArtwork || pipRoot._activeSlot < 0
            source: pipRoot.fallbackSource
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: false
        }

        // Double-buffered live artwork slots (A & B)
        Image {
            id: liveImgA
            property string requestedUrl: ""
            z: 1
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            cache: true
            opacity: 0.0
            onStatusChanged: {
                if (status === Image.Ready && requestedUrl !== "" && requestedUrl === pipRoot._pendingUrl) {
                    pipRoot._promoteSlot(0, requestedUrl)
                } else if (status === Image.Error && requestedUrl === pipRoot._pendingUrl) {
                    pipRoot._pendingUrl = ""
                }
            }
            NumberAnimation on opacity {
                id: fadeInA
                running: false
                from: 0.0
                to: 1.0
                duration: 150
                onFinished: {
                    if (pipRoot._activeSlot === 0)
                        pipRoot._hasDisplayedArtwork = true
                }
            }
        }

        Image {
            id: liveImgB
            property string requestedUrl: ""
            z: 1
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            cache: true
            opacity: 0.0
            onStatusChanged: {
                if (status === Image.Ready && requestedUrl !== "" && requestedUrl === pipRoot._pendingUrl) {
                    pipRoot._promoteSlot(1, requestedUrl)
                } else if (status === Image.Error && requestedUrl === pipRoot._pendingUrl) {
                    pipRoot._pendingUrl = ""
                }
            }
            NumberAnimation on opacity {
                id: fadeInB
                running: false
                from: 0.0
                to: 1.0
                duration: 150
                onFinished: {
                    if (pipRoot._activeSlot === 1)
                        pipRoot._hasDisplayedArtwork = true
                }
            }
        }

        // Subtle inner top/left CRT bezel vignette
        Rectangle {
            z: 3
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(2, Math.round(parent.height * 0.025))
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#70000000" }
                GradientStop { position: 1.0; color: "#00000000" }
            }
        }

        // Optional subtle classic Comcast On Demand bottom-left barker caption
        Rectangle {
            z: 4
            visible: pipRoot.showCaption && pipRoot._activeSlot >= 0 && pipRoot.captionTitle !== ""
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.round(parent.height * 0.24)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0009162B" }
                GradientStop { position: 0.30; color: "#D60A1B38" }
                GradientStop { position: 1.0; color: "#F208152C" }
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Math.round(frameArea.width * 0.035)
                anchors.rightMargin: Math.round(frameArea.width * 0.035)
                anchors.bottomMargin: Math.round(frameArea.height * 0.035)
                spacing: Math.max(1, Math.round(frameArea.height * 0.008))

                Text {
                    width: parent.width
                    text: pipRoot.captionTitle
                    color: ComcastTheme.textYellow
                    font.family: pipRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(frameArea.height * 0.078))
                    elide: Text.ElideRight
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }

                Text {
                    visible: pipRoot.captionSubtitle !== ""
                    width: parent.width
                    text: pipRoot.captionSubtitle
                    color: ComcastTheme.textWhite
                    font.family: pipRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(8, Math.round(frameArea.height * 0.062))
                    elide: Text.ElideRight
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
            }
        }
    }

    // Crisp specular edge beneath the PiP dark bezel matching the steel-blue seam
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: "#385686"
    }
}
