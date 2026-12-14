import QtQuick
import "../components"

// Classic Comcast "Find Shows" screen — D-pad navigable on-screen A-Z / 0-9 keypad +
// direct hardware keyboard typing + live Plex global search results list.
FocusScope {
    id: searchRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string query: navParams.initialQuery || ""
    property var results: []
    property bool searching: false
    property bool hasSearched: false
    property string statusNotice: ""

    // Focus pane: "keypad" | "results"
    property string focusPane: "keypad"

    // On-screen keypad: 6 cols x 6 rows (A-Z + 0-9) = 36 char keys + 1 bottom row of 4 action keys
    readonly property var charKeys: [
        "A","B","C","D","E","F",
        "G","H","I","J","K","L",
        "M","N","O","P","Q","R",
        "S","T","U","V","W","X",
        "Y","Z","0","1","2","3",
        "4","5","6","7","8","9"
    ]
    readonly property var actionKeys: [
        { id: "space", label: "SPACE" },
        { id: "del",   label: "DEL" },
        { id: "clear", label: "CLEAR" },
        { id: "save",  label: "SAVE" }
    ]

    property int keyRow: 0    // 0..5 = charKeys (6 cols), 6 = actionKeys (4 cols)
    property int keyCol: 0

    readonly property var focusedResult: (focusPane === "results" && resultsList.currentIndex >= 0 && resultsList.currentIndex < results.length)
                                         ? results[resultsList.currentIndex] : null

    function scheduleSearch() {
        statusNotice = ""
        searchDebounce.restart()
    }

    function runSearchNow() {
        searchDebounce.stop()
        var q = query.trim()
        if (q.length === 0) {
            searching = false
            hasSearched = false
            results = []
            return
        }
        searching = true
        hasSearched = true
        plexBackend.search_plex(q)
    }

    function appendChar(ch) {
        if (query.length >= 36) return
        query = query + ch
        scheduleSearch()
    }

    function backspaceChar() {
        if (query.length === 0) return
        query = query.substring(0, query.length - 1)
        scheduleSearch()
    }

    function clearQuery() {
        query = ""
        results = []
        searching = false
        hasSearched = false
        statusNotice = ""
    }

    function saveCurrentQuery() {
        var q = query.trim()
        if (q === "") {
            statusNotice = "Enter a search term before saving."
            return
        }
        plexBackend.save_search(q)
        statusNotice = "Saved \"" + q + "\" to Saved Searches."
    }

    function activateKey() {
        if (keyRow < 6) {
            var ch = charKeys[keyRow * 6 + keyCol]
            if (ch) appendChar(ch)
        } else {
            var act = actionKeys[Math.min(keyCol, actionKeys.length - 1)]
            if (!act) return
            if (act.id === "space") appendChar(" ")
            else if (act.id === "del") backspaceChar()
            else if (act.id === "clear") clearQuery()
            else if (act.id === "save") saveCurrentQuery()
        }
    }

    function openSelectedResult() {
        var item = results[resultsList.currentIndex]
        if (!item) return
        var st = { currentIndex: resultsList.currentIndex, query: query }
        if (item.type === "show") {
            searchRoot.navigateTo("ItemShow.qml", {
                item: item,
                libraryName: item.librarySectionTitle || "TV Shows"
            }, st)
        } else {
            searchRoot.navigateTo("Item.qml", {
                item: item,
                libraryName: item.librarySectionTitle || "Search"
            }, st)
        }
    }

    Timer {
        id: searchDebounce
        interval: 260
        repeat: false
        onTriggered: searchRoot.runSearchNow()
    }

    Connections {
        target: plexBackend
        function onSearchResultsLoaded(items) {
            searchRoot.searching = false
            searchRoot.results = items || []
            if (searchRoot.results.length > 0) {
                resultsList.currentIndex = 0
                resultsList.positionViewAtIndex(0, ListView.Beginning)
            }
        }
        function onErrorOccurred(msg) {
            searchRoot.searching = false
            searchRoot.statusNotice = msg
        }
    }

    Component.onCompleted: {
        if (navListState.query && query === "")
            query = navListState.query
        if (query.trim() !== "")
            runSearchNow()
    }

    focus: true

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back) {
            if (focusPane === "results") {
                focusPane = "keypad"
            } else {
                goBack()
            }
            event.accepted = true
            return
        }

        // Direct hardware keyboard typing support (works in either pane!)
        if (event.key === Qt.Key_Backspace) {
            if (query.length > 0) {
                backspaceChar()
            } else {
                goBack()
            }
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Space && focusPane === "keypad") {
            appendChar(" ")
            event.accepted = true
            return
        }
        if (event.text && event.text.length === 1 && !(event.modifiers & Qt.ControlModifier)) {
            var code = event.text.charCodeAt(0)
            var isAlnum = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122)
            if (isAlnum) {
                appendChar(event.text.toUpperCase())
                event.accepted = true
                return
            }
        }

        if (focusPane === "results") {
            if (event.key === Qt.Key_Left) {
                focusPane = "keypad"
                event.accepted = true
            } else if (event.key === Qt.Key_Up && results.length > 0) {
                resultsList.currentIndex = resultsList.currentIndex > 0 ? resultsList.currentIndex - 1 : results.length - 1
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_Down && results.length > 0) {
                resultsList.currentIndex = resultsList.currentIndex < results.length - 1 ? resultsList.currentIndex + 1 : 0
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                openSelectedResult()
                event.accepted = true
            }
            return
        }

        // Keypad D-pad navigation
        var maxCol = (keyRow < 6) ? 5 : 3
        if (event.key === Qt.Key_Left) {
            if (keyCol > 0) keyCol--
            else if (results.length > 0) focusPane = "results"
            else keyCol = maxCol
            event.accepted = true
        } else if (event.key === Qt.Key_Right) {
            if (keyCol < maxCol) keyCol++
            else if (results.length > 0) focusPane = "results"
            else keyCol = 0
            event.accepted = true
        } else if (event.key === Qt.Key_Up) {
            if (keyRow > 0) {
                keyRow--
                keyCol = Math.min(keyCol, keyRow < 6 ? 5 : 3)
            } else {
                keyRow = 6
                keyCol = Math.min(keyCol, 3)
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (keyRow < 6) {
                keyRow++
                keyCol = Math.min(keyCol, keyRow < 6 ? 5 : 3)
            } else {
                keyRow = 0
                keyCol = Math.min(keyCol, 5)
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            activateKey()
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: "Find Shows"
        sectionIcon: "search"
        infoTitle: focusedResult
                   ? (focusedResult.title || "")
                   : (query !== "" ? ("Search: \"" + query + "\"") : "Search TV & On Demand")
        infoSubtitle: focusedResult && typeof moduleRoot !== "undefined" && moduleRoot
                      ? moduleRoot.formatMetadataLine(focusedResult)
                      : (searching ? "Searching Plex..."
                         : (hasSearched ? (results.length + (results.length === 1 ? " Match Found" : " Matches Found")) : ""))
        infoDescription: {
            if (statusNotice !== "") return statusNotice
            if (focusedResult) return focusedResult.summary || "Press Select to view details and watch."
            return "Use the keypad or type on a keyboard to search movies, TV shows, and episodes."
        }
        pipImageUrl: focusedResult ? (focusedResult.artUrl || focusedResult.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Key / Open   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: results.length > 0
                         ? (focusPane === "results"
                            ? ("Result " + (resultsList.currentIndex + 1) + " of " + results.length)
                            : (results.length + (results.length === 1 ? " Result (\u25BA)" : " Results (\u25BA)")))
                         : ""

        Item {
            anchors.fill: parent

            readonly property real padX: shell.contentMarginX
            readonly property real padY: Math.round(parent.height * 0.04)
            readonly property real usableW: parent.width - padX * 2
            readonly property real usableH: parent.height - padY * 2
            readonly property real gapW: Math.round(usableW * 0.028)
            readonly property real leftW: Math.round(usableW * 0.46)
            readonly property real rightW: usableW - leftW - gapW

            // LEFT PANE: Query Box + Classic Comcast On-Screen Keypad
            Item {
                x: parent.padX
                y: parent.padY
                width: parent.leftW
                height: parent.usableH

                // Query readout bar
                Rectangle {
                    id: queryBox
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Math.round(parent.height * 0.145)
                    radius: Math.max(3, Math.round(height * 0.22))
                    color: "#0A1B3D"
                    border.width: 2
                    border.color: searchRoot.focusPane === "keypad" ? ComcastTheme.textYellow : "#5B83BD"

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Math.round(parent.height * 0.35)
                        anchors.rightMargin: Math.round(parent.height * 0.35)
                        anchors.verticalCenter: parent.verticalCenter
                        text: searchRoot.query !== "" ? (searchRoot.query + (searchRoot.focusPane === "keypad" ? "_" : "")) : "Type to search..."
                        color: searchRoot.query !== "" ? ComcastTheme.textYellow : "#7FA2D4"
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(parent.height * 0.56))
                        elide: Text.ElideLeft
                    }
                }

                // 6x6 Character Keypad + 1x4 Action Row
                Item {
                    id: keypadArea
                    anchors.top: queryBox.bottom
                    anchors.topMargin: Math.round(parent.height * 0.035)
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    readonly property real keyGap: Math.max(2, Math.round(height * 0.018))
                    readonly property real cellH: Math.floor((height - keyGap * 6) / 7)
                    readonly property real cellW6: Math.floor((width - keyGap * 5) / 6)
                    readonly property real cellW4: Math.floor((width - keyGap * 3) / 4)

                    Repeater {
                        model: searchRoot.charKeys
                        Rectangle {
                            readonly property int r: Math.floor(index / 6)
                            readonly property int c: index % 6
                            readonly property bool isSel: searchRoot.focusPane === "keypad" && searchRoot.keyRow === r && searchRoot.keyCol === c

                            x: c * (keypadArea.cellW6 + keypadArea.keyGap)
                            y: r * (keypadArea.cellH + keypadArea.keyGap)
                            width: keypadArea.cellW6
                            height: keypadArea.cellH
                            radius: Math.max(3, Math.round(height * 0.25))
                            border.width: 1
                            border.color: isSel ? "#FFFFFF" : "#6F92C4"
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: isSel ? ComcastTheme.pillYellowTop : "#3A66AE" }
                                GradientStop { position: 1.0; color: isSel ? ComcastTheme.pillYellowBot : "#1C3B73" }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: isSel ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
                                font.family: shell.fontBold
                                font.bold: true
                                font.pixelSize: Math.max(9, Math.round(parent.height * 0.56))
                            }
                        }
                    }

                    // Bottom action keys: SPACE, DEL, CLEAR, SAVE
                    Repeater {
                        model: searchRoot.actionKeys
                        Rectangle {
                            readonly property bool isSel: searchRoot.focusPane === "keypad" && searchRoot.keyRow === 6 && searchRoot.keyCol === index

                            x: index * (keypadArea.cellW4 + keypadArea.keyGap)
                            y: 6 * (keypadArea.cellH + keypadArea.keyGap)
                            width: keypadArea.cellW4
                            height: keypadArea.cellH
                            radius: Math.max(3, Math.round(height * 0.28))
                            border.width: 1
                            border.color: isSel ? "#FFFFFF" : "#8BB0DF"
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: isSel ? ComcastTheme.pillYellowTop : "#4C79BC" }
                                GradientStop { position: 1.0; color: isSel ? ComcastTheme.pillYellowBot : "#254A8A" }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: isSel ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
                                font.family: shell.fontNarrow
                                font.bold: true
                                font.pixelSize: Math.max(8, Math.round(parent.height * 0.48))
                            }
                        }
                    }
                }
            }

            // RIGHT PANE: Live Plex Search Results List
            Rectangle {
                x: parent.padX + parent.leftW + parent.gapW
                y: parent.padY
                width: parent.rightW
                height: parent.usableH
                radius: Math.max(4, Math.round(shell.stageH * 0.01))
                color: "#0F2652"
                border.width: searchRoot.focusPane === "results" ? 2 : 1
                border.color: searchRoot.focusPane === "results" ? ComcastTheme.textYellow : "#4A73B0"
                clip: true

                Text {
                    visible: searchRoot.results.length === 0
                    anchors.centerIn: parent
                    width: parent.width * 0.84
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: searchRoot.searching
                          ? "Searching Plex..."
                          : (searchRoot.hasSearched ? "No matching titles found." : "Results will appear here as you type.")
                    color: ComcastTheme.textMuted
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(parent.height * 0.072))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }

                ListView {
                    id: resultsList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: searchRoot.results
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / 6))

                    delegate: ComcastListRow {
                        width: resultsList.width
                        height: resultsList.rowH
                        rowIndex: index
                        prefixText: modelData.type === "show" ? "TV" : (modelData.type === "episode" ? "EP" : "")
                        title: modelData.type === "episode" && modelData.grandparentTitle
                               ? (modelData.grandparentTitle + ": " + (modelData.title || ""))
                               : (modelData.title || "")
                        rightText: modelData.year ? String(modelData.year) : ""
                        badgeText: (typeof moduleRoot !== "undefined" && moduleRoot)
                                   ? moduleRoot.formatResolutionBadge(modelData.videoResolution) : ""
                        selected: searchRoot.focusPane === "results" && resultsList.currentIndex === index
                    }
                }
            }
        }
    }
}
