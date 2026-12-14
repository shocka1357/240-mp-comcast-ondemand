pragma Singleton
import QtQuick

QtObject {
    // --- Exact Sampled Comcast i-Guide / On Demand Palette ---
    // Core solid Motorola DCT cable-box navy
    readonly property color headerTop:        "#1A3665"
    readonly property color headerBottom:     "#183668"
    readonly property color bodyTop:          "#1A3665"
    readonly property color bodyMid:          "#1A3665"
    readonly property color bodyBottom:       "#1A3665"

    // Middle Steel-Blue Info Banner (calm slate-blue to powdery pale ice-blue)
    readonly property color bannerStop0:      "#274978"
    readonly property color bannerStop1:      "#355988"
    readonly property color bannerStop2:      "#5A7AA5"
    readonly property color bannerStop3:      "#8BA5CA"
    readonly property color bannerStop4:      "#A6BCD8"
    readonly property color bannerStop5:      "#3B5B87"

    // Chrome Dividers & Bevels
    readonly property color grooveDark:       "#0F2242"
    readonly property color grooveHighlight:  "#7FA0CC"
    readonly property color pipBezel:         "#0E1624"

    // Bottom Steel-Blue Chrome Footer (top-lit rounded bar fading darker downward)
    readonly property color footerTop:        "#6D8DBD"
    readonly property color footerMid:        "#5576A6"
    readonly property color footerBottom:     "#345C8B"

    // Pill Buttons (FLAT solid fills — zero glossy gradient!)
    readonly property color pillFillBlue:     "#2B5391"
    readonly property color pillFillYellow:   "#FAF49E"
    readonly property color pillRimLight:     "#B4C2D6"
    readonly property color pillRimMid:       "#8294B0"
    readonly property color pillRimDark:      "#5B7092"
    readonly property color pillSelRimLight:  "#D6DEEA"
    readonly property color pillSelRimMid:    "#98A5B8"

    // Text & Shadows
    readonly property color textWhite:        "#F4F7FC"
    readonly property color textMuted:        "#CBD9EE"
    readonly property color textYellow:       "#ECE791"
    readonly property color textSelectedDark: "#191E24"
    readonly property color textShadow:       "#0A172E"

    // Red ON DEMAND / TV GUIDE Square Badge
    readonly property color badgeRed:         "#DC2321"
    readonly property color badgeRedLight:    "#E95C59"
    readonly property color badgeRedDark:     "#9D1716"

    // List Row Styling (flat solid rows matching pills)
    readonly property color listRowEven:      "#204076"
    readonly property color listRowOdd:       "#1B3768"
    readonly property color listDivider:      "#365A93"
    readonly property color hdBadgeBg:        "#2B5391"
    readonly property color hdBadgeBorder:    "#9EB2CE"

    // Modal Overlay
    readonly property color modalScrim:       "#A8091529"
    readonly property color modalBgTop:       "#1D3B6E"
    readonly property color modalBgBottom:    "#152D57"
    readonly property color modalBorder:      "#9FB2CE"

    // Proportion Constants (measured 1:1 from 4:3 reference screenshot)
    readonly property real headerHeightRatio: 0.182
    readonly property real bannerBottomRatio: 0.405
    readonly property real leftColWidthRatio: 0.586
    readonly property real footerTopRatio:    0.920
    readonly property real stageMarginXRatio: 0.074
}
