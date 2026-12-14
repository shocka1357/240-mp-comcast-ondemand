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

        // Always-available retro On Demand fallback promo
        Image {
            id: fallbackImg
            anchors.fill: parent
            source: pipRoot.fallbackSource
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: false
        }

        // Live Plex artwork (movie backdrop / poster / episode still)
        Image {
            id: liveImg
            anchors.fill: parent
            source: pipRoot.imageUrl
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            cache: true
            opacity: status === Image.Ready ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        // Subtle inner top/left CRT bezel vignette
        Rectangle {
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
            visible: pipRoot.showCaption && liveImg.status === Image.Ready && pipRoot.captionTitle !== ""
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
