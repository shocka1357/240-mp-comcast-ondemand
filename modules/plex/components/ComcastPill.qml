import QtQuick

// Authentic Comcast On Demand / i-Guide glossy stadium pill button.
// Matches the 3D silver-blue beveled rim, subtle dark drop shadow, glossy navy fill,
// and luminous butter-yellow focused state with crisp dark text.
Item {
    id: pillRoot

    property string text: ""
    property string secondaryText: ""
    property bool selected: false
    property bool dimmed: false
    property real fontPixelSize: Math.max(10, Math.round(height * 0.48))
    property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                              ? root.comcastFontBold : "Liberation Sans"

    readonly property real outerRadius: height / 2
    readonly property real bevelThickness: Math.max(2, Math.round(height * 0.085))
    readonly property real grooveThickness: Math.max(1, Math.round(height * 0.035))

    opacity: dimmed ? 0.55 : 1.0

    // Outer dark drop shadow beneath pill
    Rectangle {
        x: Math.max(1, Math.round(pillRoot.height * 0.035))
        y: Math.max(2, Math.round(pillRoot.height * 0.075))
        width: pillRoot.width
        height: pillRoot.height
        radius: pillRoot.outerRadius
        color: "#66040D1E"
    }

    // Outer 3D metallic silver-blue beveled ring
    Rectangle {
        id: outerBevel
        anchors.fill: parent
        radius: pillRoot.outerRadius
        border.width: 1
        border.color: pillRoot.selected ? "#8CA3C7" : "#445D89"
        gradient: Gradient {
            GradientStop { position: 0.00; color: pillRoot.selected ? ComcastTheme.pillSelBevelTop : ComcastTheme.pillBevelTop }
            GradientStop { position: 0.42; color: pillRoot.selected ? ComcastTheme.pillSelBevelMid : ComcastTheme.pillBevelMid }
            GradientStop { position: 0.78; color: pillRoot.selected ? "#D4E0F2" : "#A2B7D6" }
            GradientStop { position: 1.00; color: pillRoot.selected ? ComcastTheme.pillSelBevelBot : ComcastTheme.pillBevelBottom }
        }
    }

    // Inner recessed hairline groove between metallic rim and glossy pill face
    Rectangle {
        id: innerGroove
        anchors.fill: parent
        anchors.margins: pillRoot.bevelThickness
        radius: Math.max(2, height / 2)
        color: pillRoot.selected ? ComcastTheme.pillSelGroove : ComcastTheme.pillInnerGroove
    }

    // Glossy stadium fill (deep Comcast blue or luminous butter-yellow)
    Rectangle {
        id: pillFace
        anchors.fill: innerGroove
        anchors.margins: pillRoot.grooveThickness
        radius: Math.max(2, height / 2)
        gradient: Gradient {
            GradientStop { position: 0.00; color: pillRoot.selected ? ComcastTheme.pillYellowTop : ComcastTheme.pillBlueTop }
            GradientStop { position: 0.44; color: pillRoot.selected ? ComcastTheme.pillYellowMid : ComcastTheme.pillBlueMid }
            GradientStop { position: 0.76; color: pillRoot.selected ? ComcastTheme.pillYellowLow : ComcastTheme.pillBlueDeep }
            GradientStop { position: 1.00; color: pillRoot.selected ? ComcastTheme.pillYellowBot : ComcastTheme.pillBlueBottom }
        }

        // Subtle upper gloss specular reflection band
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: parent.radius * 0.45
            anchors.rightMargin: parent.radius * 0.45
            height: Math.max(2, Math.round(parent.height * 0.34))
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: pillRoot.selected ? "#52FFFFFF" : "#34FFFFFF" }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
        }
    }

    // Label layout: centered when single label, or left-label + right-value when secondaryText is present
    Item {
        anchors.fill: pillFace
        anchors.leftMargin: Math.round(pillRoot.height * 0.44)
        anchors.rightMargin: Math.round(pillRoot.height * 0.44)

        // Centered single-label drop shadow (unselected only — selected uses razor-sharp charcoal text)
        Text {
            visible: pillRoot.secondaryText === "" && !pillRoot.selected
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: Math.max(1, Math.round(pillRoot.fontPixelSize * 0.06))
            anchors.verticalCenterOffset: Math.max(1, Math.round(pillRoot.fontPixelSize * 0.07))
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

        // Two-part label (left name + right value, e.g. Settings pills)
        Item {
            visible: pillRoot.secondaryText !== ""
            anchors.fill: parent

            Text {
                id: valText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: pillRoot.secondaryText
                color: pillRoot.selected ? "#232B3A" : ComcastTheme.textYellow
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
