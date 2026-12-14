pragma Singleton
import QtQuick

QtObject {
    // --- Core Navy Surfaces ---
    readonly property color headerTop:        "#143063"
    readonly property color headerBottom:     "#1B3E78"
    readonly property color bodyTop:          "#183B77"
    readonly property color bodyMid:          "#143165"
    readonly property color bodyBottom:       "#112956"

    // --- Metallic Steel-Blue Info Banner ---
    readonly property color bannerStop0:      "#183C78"
    readonly property color bannerStop1:      "#234E92"
    readonly property color bannerStop2:      "#4F7ABA"
    readonly property color bannerStop3:      "#7BA3D9"
    readonly property color bannerStop4:      "#8AB2E5"
    readonly property color bannerStop5:      "#234378"

    // --- Chrome Dividers & Bevels ---
    readonly property color grooveDark:       "#0A1833"
    readonly property color grooveHighlight:  "#7FA7DC"
    readonly property color pipBezel:         "#0B111C"

    // --- Bottom Metallic Steel-Blue Footer Bar ---
    readonly property color footerTop:        "#4A72AC"
    readonly property color footerMid:        "#7299CF"
    readonly property color footerBottom:     "#4E77B2"

    // --- Glossy Pill Unselected ---
    readonly property color pillBevelTop:     "#DCE6F4"
    readonly property color pillBevelMid:     "#8298BC"
    readonly property color pillBevelBottom:  "#BACBE3"
    readonly property color pillInnerGroove:  "#132952"
    readonly property color pillBlueTop:      "#4170B8"
    readonly property color pillBlueMid:      "#274E90"
    readonly property color pillBlueDeep:     "#1E3E78"
    readonly property color pillBlueBottom:   "#3562AA"

    // --- Glossy Pill Selected (Butter Yellow) ---
    readonly property color pillSelBevelTop:  "#F5F8FD"
    readonly property color pillSelBevelMid:  "#AEBFE0"
    readonly property color pillSelBevelBot:  "#E4EDF9"
    readonly property color pillSelGroove:    "#A69028"
    readonly property color pillYellowTop:    "#FFFCC4"
    readonly property color pillYellowMid:    "#F7E981"
    readonly property color pillYellowLow:    "#EAD257"
    readonly property color pillYellowBot:    "#DFC445"

    // --- Text & Shadows ---
    readonly property color textWhite:        "#FFFFFF"
    readonly property color textMuted:        "#C7DBF5"
    readonly property color textYellow:       "#F6ED8B"
    readonly property color textSelectedDark: "#11151C"
    readonly property color textShadow:       "#071329"

    // --- Red On Demand / TV Guide Badge ---
    readonly property color badgeRedTop:      "#EA2A22"
    readonly property color badgeRedMid:      "#CE1D18"
    readonly property color badgeRedBottom:   "#AF1310"
    readonly property color badgeRedSheen:    "#F88782"
    readonly property color badgeRedBorder:   "#730E0D"

    // --- List Row Styling ---
    readonly property color listRowEven:      "#15346B"
    readonly property color listRowOdd:       "#112B5B"
    readonly property color listDivider:      "#274B87"
    readonly property color hdBadgeBg:        "#254C8D"
    readonly property color hdBadgeBorder:    "#8FB4E5"

    // --- Modal Overlay ---
    readonly property color modalScrim:       "#B0061126"
    readonly property color modalBgTop:       "#193D7A"
    readonly property color modalBgBottom:    "#102750"
    readonly property color modalBorder:      "#8EB3E2"

    // --- Proportion Constants (matching 4:3 reference image) ---
    readonly property real headerHeightRatio: 0.182
    readonly property real bannerBottomRatio: 0.405
    readonly property real leftColWidthRatio: 0.586
    readonly property real footerTopRatio:    0.920
    readonly property real stageMarginXRatio: 0.072
}
