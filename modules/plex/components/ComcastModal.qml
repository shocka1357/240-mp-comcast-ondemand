import QtQuick

// Authentic Comcast On Demand beveled dialog modal (More Info, Play/Shuffle choice,
// Resume prompt, Quit confirmation, etc.).
FocusScope {
    id: modalRoot

    property string title: ""
    property string subtitle: ""
    property string bodyText: ""
    property var metaLines: []        // optional [{ label, value }] rows for More Info
    property var buttons: []          // [{ label, action }]
    property int selectedIndex: 0
    property string footerHint: ""

    signal activated(string action)
    signal closed()

    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"
    property string fontRegular: (typeof root !== "undefined" && root.comcastFontRegular)
                                 ? root.comcastFontRegular : "Liberation Sans"

    visible: false
    focus: visible
    z: 500

    function open(initialIndex) {
        selectedIndex = initialIndex !== undefined ? initialIndex : 0
        visible = true
        forceActiveFocus()
    }

    function close() {
        visible = false
        closed()
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            close()
            event.accepted = true
            return
        }
        if (buttons.length === 0) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                close()
                event.accepted = true
            }
            return
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
            selectedIndex = (selectedIndex - 1 + buttons.length) % buttons.length
            event.accepted = true
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
            selectedIndex = (selectedIndex + 1) % buttons.length
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var btn = buttons[selectedIndex]
            close()
            if (btn) activated(btn.action)
            event.accepted = true
        }
    }

    // Dimmed backdrop scrim
    Rectangle {
        anchors.fill: parent
        color: ComcastTheme.modalScrim
    }

    // Centered beveled Comcast dialog panel
    readonly property real stageW: Math.min(width, height * 4.0 / 3.0)
    readonly property real stageH: height

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: Math.round(modalRoot.stageW * 0.78)
        height: Math.min(Math.round(modalRoot.stageH * 0.76), contentCol.implicitHeight + Math.round(modalRoot.stageH * 0.14))
        radius: Math.max(6, Math.round(modalRoot.stageH * 0.02))
        border.width: Math.max(2, Math.round(modalRoot.stageH * 0.006))
        border.color: ComcastTheme.modalBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: ComcastTheme.modalBgTop }
            GradientStop { position: 1.0; color: ComcastTheme.modalBgBottom }
        }
        clip: true

        // Top metallic steel-blue header bar
        Rectangle {
            id: modalHeader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(modalRoot.stageH * 0.095)
            gradient: Gradient {
                GradientStop { position: 0.0; color: ComcastTheme.bannerStop0 }
                GradientStop { position: 0.55; color: ComcastTheme.bannerStop2 }
                GradientStop { position: 0.94; color: ComcastTheme.bannerStop3 }
                GradientStop { position: 1.0; color: ComcastTheme.grooveDark }
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Math.round(panel.width * 0.045)
                anchors.rightMargin: Math.round(panel.width * 0.045)
                spacing: 1

                Text {
                    width: parent.width
                    text: modalRoot.title
                    color: ComcastTheme.textYellow
                    font.family: modalRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(12, Math.round(modalRoot.stageH * 0.040))
                    elide: Text.ElideRight
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }

                Text {
                    visible: modalRoot.subtitle !== ""
                    width: parent.width
                    text: modalRoot.subtitle
                    color: ComcastTheme.textWhite
                    font.family: modalRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(modalRoot.stageH * 0.028))
                    elide: Text.ElideRight
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
            }
        }

        // Body content + buttons
        Column {
            id: contentCol
            anchors.top: modalHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: Math.round(modalRoot.stageH * 0.025)
            anchors.leftMargin: Math.round(panel.width * 0.045)
            anchors.rightMargin: Math.round(panel.width * 0.045)
            spacing: Math.round(modalRoot.stageH * 0.020)

            // Optional metadata key/value lines (Director, Cast, Genres, Studio, etc.)
            Column {
                visible: modalRoot.metaLines.length > 0
                width: parent.width
                spacing: Math.max(3, Math.round(modalRoot.stageH * 0.010))

                Repeater {
                    model: modalRoot.metaLines
                    Row {
                        width: parent.width
                        spacing: Math.round(panel.width * 0.02)

                        Text {
                            text: (modelData.label || "") + ":"
                            color: ComcastTheme.textYellow
                            font.family: modalRoot.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(10, Math.round(modalRoot.stageH * 0.030))
                            style: Text.Raised
                            styleColor: ComcastTheme.textShadow
                        }

                        Text {
                            width: parent.width - x
                            text: modelData.value || ""
                            color: ComcastTheme.textWhite
                            font.family: modalRoot.fontRegular
                            font.pixelSize: Math.max(10, Math.round(modalRoot.stageH * 0.030))
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            style: Text.Raised
                            styleColor: ComcastTheme.textShadow
                        }
                    }
                }
            }

            // Body synopsis / description text
            Text {
                visible: modalRoot.bodyText !== ""
                width: parent.width
                text: modalRoot.bodyText
                color: ComcastTheme.textWhite
                font.family: modalRoot.fontRegular
                font.pixelSize: Math.max(10, Math.round(modalRoot.stageH * 0.032))
                lineHeight: 1.24
                wrapMode: Text.WordWrap
                maximumLineCount: modalRoot.metaLines.length > 0 ? 5 : 7
                elide: Text.ElideRight
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            // Action pills
            Column {
                visible: modalRoot.buttons.length > 0
                width: parent.width
                spacing: Math.round(modalRoot.stageH * 0.014)

                Repeater {
                    model: modalRoot.buttons
                    ComcastPill {
                        width: Math.round(parent.width * 0.72)
                        height: Math.round(modalRoot.stageH * 0.070)
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label || ""
                        selected: index === modalRoot.selectedIndex
                        fontPixelSize: Math.max(10, Math.round(modalRoot.stageH * 0.034))
                    }
                }
            }

            // Footer hint inside modal
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: modalRoot.footerHint !== ""
                      ? modalRoot.footerHint
                      : ((root.hints.back || "[ESC]") + " Close  \u2022  " + (root.hints.select || "[ENTER]") + " Select")
                color: ComcastTheme.textMuted
                font.family: modalRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(9, Math.round(modalRoot.stageH * 0.026))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }
        }
    }
}
