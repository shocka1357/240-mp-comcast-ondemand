import QtQuick

// Authentic Comcast On Demand scrollable list row for Movies, TV Episodes, Live TV, Search, etc.
Item {
    id: rowRoot

    property string title: ""
    property string prefixText: ""
    property string rightText: ""
    property string badgeText: ""        // e.g. "HD", "4K", "NEW"
    property bool selected: false
    property bool dimmed: false
    property bool watched: false
    property bool showWatched: false
    property real progressRatio: 0.0     // 0.0..1.0 in-progress bar
    property int rowIndex: 0
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"
    property string fontNarrow: (typeof root !== "undefined" && root.comcastFontNarrowBold)
                                ? root.comcastFontNarrowBold : "Liberation Sans Narrow"

    readonly property real fontPx: Math.max(10, Math.round(height * 0.50))

    // Row background (butter-yellow gradient when focused, alternating subtle navy bands when idle)
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: rowRoot.selected ? Math.max(3, Math.round(height * 0.16)) : 0
        border.width: rowRoot.selected ? Math.max(1, Math.round(height * 0.05)) : 0
        border.color: rowRoot.selected ? "#E8F0FC" : "transparent"
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: rowRoot.selected
                       ? ComcastTheme.pillYellowTop
                       : (rowRoot.rowIndex % 2 === 0 ? ComcastTheme.listRowEven : ComcastTheme.listRowOdd)
            }
            GradientStop {
                position: 0.55
                color: rowRoot.selected
                       ? ComcastTheme.pillYellowMid
                       : (rowRoot.rowIndex % 2 === 0 ? "#143166" : "#102855")
            }
            GradientStop {
                position: 1.0
                color: rowRoot.selected
                       ? ComcastTheme.pillYellowBot
                       : (rowRoot.rowIndex % 2 === 0 ? "#122D5E" : "#0E254E")
            }
        }
    }

    // Subtle bottom hairline separator for unselected rows
    Rectangle {
        visible: !rowRoot.selected
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: ComcastTheme.listDivider
        opacity: 0.45
    }

    // Right metadata cluster: progress bar, HD/4K badge, runtime/channel, watched checkmark
    Row {
        id: rightCluster
        anchors.right: parent.right
        anchors.rightMargin: Math.round(rowRoot.height * 0.38)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.max(4, Math.round(rowRoot.height * 0.24))

        // In-progress mini bar
        Rectangle {
            visible: rowRoot.progressRatio > 0.01 && rowRoot.progressRatio < 0.99
            width: Math.max(24, Math.round(rowRoot.height * 1.45))
            height: Math.max(5, Math.round(rowRoot.height * 0.22))
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: rowRoot.selected ? "#3E3714" : "#0A1B3D"
            border.width: 1
            border.color: rowRoot.selected ? "#6E5E1A" : "#4E78B8"

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: 1
                width: Math.max(2, (parent.width - 2) * Math.min(1.0, Math.max(0.0, rowRoot.progressRatio)))
                radius: height / 2
                color: rowRoot.selected ? "#11151C" : ComcastTheme.textYellow
            }
        }

        // Crisp HD / 4K badge
        Rectangle {
            visible: rowRoot.badgeText !== ""
            width: badgeLabel.implicitWidth + Math.max(6, Math.round(rowRoot.height * 0.28))
            height: Math.max(12, Math.round(rowRoot.height * 0.56))
            radius: Math.max(2, Math.round(height * 0.2))
            anchors.verticalCenter: parent.verticalCenter
            color: rowRoot.selected ? "#1F3B6E" : ComcastTheme.hdBadgeBg
            border.width: 1
            border.color: rowRoot.selected ? "#11151C" : ComcastTheme.hdBadgeBorder

            Text {
                id: badgeLabel
                anchors.centerIn: parent
                text: rowRoot.badgeText
                color: ComcastTheme.textWhite
                font.family: rowRoot.fontNarrow
                font.bold: true
                font.pixelSize: Math.max(8, Math.round(rowRoot.height * 0.36))
            }
        }

        // Right-aligned info (runtime, item count, etc.)
        Text {
            visible: rowRoot.rightText !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: rowRoot.rightText
            color: rowRoot.selected ? "#1D2430" : ComcastTheme.textMuted
            font.family: rowRoot.fontBold
            font.bold: true
            font.pixelSize: Math.max(9, Math.round(rowRoot.fontPx * 0.84))
            style: rowRoot.selected ? Text.Normal : Text.Raised
            styleColor: ComcastTheme.textShadow
        }

        // Watched checkmark indicator
        Text {
            visible: rowRoot.showWatched && rowRoot.watched
            anchors.verticalCenter: parent.verticalCenter
            text: "\u2713"
            color: rowRoot.selected ? "#183B77" : "#8CC2FF"
            font.family: rowRoot.fontBold
            font.bold: true
            font.pixelSize: Math.max(9, Math.round(rowRoot.fontPx * 0.92))
        }
    }

    // Left cluster: optional prefix (channel number / S1E2) + title
    Item {
        anchors.left: parent.left
        anchors.leftMargin: Math.round(rowRoot.height * 0.38)
        anchors.right: rightCluster.left
        anchors.rightMargin: Math.round(rowRoot.height * 0.35)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        opacity: (!rowRoot.selected && (rowRoot.dimmed || (rowRoot.showWatched && rowRoot.watched))) ? 0.62 : 1.0

        Text {
            id: prefixLabel
            visible: rowRoot.prefixText !== ""
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: rowRoot.prefixText
            color: rowRoot.selected ? "#183B77" : ComcastTheme.textYellow
            font.family: rowRoot.fontBold
            font.bold: true
            font.pixelSize: rowRoot.fontPx
            style: rowRoot.selected ? Text.Normal : Text.Raised
            styleColor: ComcastTheme.textShadow
        }

        Text {
            anchors.left: prefixLabel.visible ? prefixLabel.right : parent.left
            anchors.leftMargin: prefixLabel.visible ? Math.round(rowRoot.height * 0.32) : 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: rowRoot.title
            color: rowRoot.selected ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
            font.family: rowRoot.fontBold
            font.bold: true
            font.pixelSize: rowRoot.fontPx
            elide: Text.ElideRight
            style: rowRoot.selected ? Text.Normal : Text.Raised
            styleColor: ComcastTheme.textShadow
        }
    }
}
