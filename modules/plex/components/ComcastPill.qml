import QtQuick

// Authentic 1:1 Comcast On Demand / i-Guide stadium pill button.
// Flat solid fill (#2B5391 blue unselected, #FAF49E pale butter-yellow selected)
// with clean silver-blue outer rim — NO glossy gradient or shine overlay.
Item {
    id: pillRoot

    property string text: ""
    property string secondaryText: ""
    property bool selected: false
    property bool dimmed: false
    property real fontPixelSize: Math.max(10, Math.round(height * 0.52))
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property real outerRadius: height / 2
    readonly property real rimWidth: Math.max(2, Math.round(height * 0.088))

    opacity: dimmed ? 0.58 : 1.0

    // Subtle dark outer edge shadow matching the real Motorola i-Guide pill outline
    Rectangle {
        x: 0
        y: Math.max(1, Math.round(pillRoot.height * 0.04))
        width: pillRoot.width
        height: pillRoot.height
        radius: pillRoot.outerRadius
        color: "#4A09152B"
    }

    // Soft metallic grey-blue outer rim (single clean border ring)
    Rectangle {
        id: pillBody
        anchors.fill: parent
        radius: pillRoot.outerRadius
        color: pillRoot.selected ? ComcastTheme.pillFillYellow : ComcastTheme.pillFillBlue
        border.width: pillRoot.rimWidth
        border.color: pillRoot.selected ? ComcastTheme.pillSelRimLight : ComcastTheme.pillRimLight
    }

    // Crisp outer 1px hairline to soften the rim transition into the navy background
    Rectangle {
        anchors.fill: parent
        radius: pillRoot.outerRadius
        color: "transparent"
        border.width: 1
        border.color: pillRoot.selected ? ComcastTheme.pillSelRimMid : ComcastTheme.pillRimDark
    }

    // Label layout: centered when single label, or left-label + right-value when secondaryText is set
    Item {
        anchors.fill: parent
        anchors.leftMargin: Math.round(pillRoot.height * 0.46)
        anchors.rightMargin: Math.round(pillRoot.height * 0.46)

        // Centered single-label crisp drop shadow (unselected only)
        Text {
            visible: pillRoot.secondaryText === "" && !pillRoot.selected
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: Math.max(1, Math.round(pillRoot.fontPixelSize * 0.07))
            anchors.verticalCenterOffset: Math.max(1, Math.round(pillRoot.fontPixelSize * 0.08))
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: pillRoot.text
            color: ComcastTheme.textShadow
            font.family: pillRoot.fontBold
            font.bold: true
            font.pixelSize: pillRoot.fontPixelSize
            elide: Text.ElideRight
        }

        // Centered single-label foreground
        Text {
            visible: pillRoot.secondaryText === ""
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: pillRoot.text
            color: pillRoot.selected ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
            font.family: pillRoot.fontBold
            font.bold: true
            font.pixelSize: pillRoot.fontPixelSize
            elide: Text.ElideRight
        }

        // Two-part label (left label + right value, e.g. Settings / Profile pills)
        Item {
            visible: pillRoot.secondaryText !== ""
            anchors.fill: parent

            Text {
                id: valText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: pillRoot.secondaryText
                color: pillRoot.selected ? "#262D38" : ComcastTheme.textYellow
                font.family: pillRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(9, Math.round(pillRoot.fontPixelSize * 0.86))
                style: pillRoot.selected ? Text.Normal : Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            Text {
                anchors.left: parent.left
                anchors.right: valText.left
                anchors.rightMargin: Math.round(pillRoot.height * 0.25)
                anchors.verticalCenter: parent.verticalCenter
                text: pillRoot.text
                color: pillRoot.selected ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
                font.family: pillRoot.fontBold
                font.bold: true
                font.pixelSize: pillRoot.fontPixelSize
                elide: Text.ElideRight
                style: pillRoot.selected ? Text.Normal : Text.Raised
                styleColor: ComcastTheme.textShadow
            }
        }
    }
}
