import QtQuick
import "../../plex/components"

// Comcast On Demand YouTube Search — remote / D-pad navigable A–Z / 0–9 +
// SPACE / BKSP / CLEAR / SEARCH keypad with direct physical keyboard typing
// and scrollable video results (thumbnail, title, channel, duration).
FocusScope {
    id: searchRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string query: navParams.initialQuery || ""
    property string statusNotice: ""
    property bool hasSearched: false
    property bool pendingAutoFocusResults: false
    property int pendingRestoreIndex: -1
    property int loadingDots: 1

    // Teardown-safe reactive bindings to YouTubeBackend
    readonly property var results: youtubeBackend ? (youtubeBackend.searchResults || []) : []
    readonly property bool searching: youtubeBackend ? youtubeBackend.searching : false
    readonly property string searchError: youtubeBackend ? (youtubeBackend.searchError || "") : ""
    readonly property string activeQuery: youtubeBackend ? (youtubeBackend.searchQuery || "") : ""

    // Teardown-safe adaptive input hints mirrored from Main.qml root
    readonly property string hintSelect:   (typeof root !== "undefined" && root && root.hints && root.hints.select)   ? root.hints.select   : "[ENTER]"
    readonly property string hintNavigate: (typeof root !== "undefined" && root && root.hints && root.hints.navigate) ? root.hints.navigate : "[ARROWS]"
    readonly property string hintBrowse:   (typeof root !== "undefined" && root && root.hints && root.hints.browse)   ? root.hints.browse   : "[\u25C4\u25BA]"
    readonly property string hintBack:     (typeof root !== "undefined" && root && root.hints && root.hints.back)     ? root.hints.back     : "[ESC]"

    // Focus pane: "keypad" | "results"
    property string focusPane: "keypad"

    // Watch Later modal state
    property bool wlRemoveMode: false

    // On-screen keypad: 6x6 (A-Z + 0-9) + 1x4 action bar (SPACE, BKSP, CLEAR, SEARCH)
    readonly property var charKeys: [
        "A","B","C","D","E","F",
        "G","H","I","J","K","L",
        "M","N","O","P","Q","R",
        "S","T","U","V","W","X",
        "Y","Z","0","1","2","3",
        "4","5","6","7","8","9"
    ]
    readonly property var actionKeys: [
        { id: "space",  label: "SPACE"  },
        { id: "bksp",   label: "BKSP"   },
        { id: "clear",  label: "CLEAR"  },
        { id: "search", label: "SEARCH" }
    ]

    property int keyRow: 0    // 0..5 = charKeys (6 cols), 6 = actionKeys (4 cols)
    property int keyCol: 0

    readonly property int maxQueryLength: 60

    readonly property var focusedResult: (focusPane === "results"
                                          && resultsList.currentIndex >= 0
                                          && resultsList.currentIndex < results.length)
                                         ? results[resultsList.currentIndex] : null

    function resultChannelName(v) {
        if (!v) return ""
        return v.channelName || v.channel || ""
    }

    function resultThumbUrl(v) {
        if (!v) return ""
        return v.thumbUrl || v.thumbnail || ""
    }

    function resultDurationText(v) {
        if (!v) return ""
        if (v.durationText && v.durationText !== "") return v.durationText
        if (v.isLive) return "LIVE"
        var sec = Number(v.duration || 0)
        if (!isFinite(sec) || sec <= 0) return ""
        var total = Math.round(sec)
        var h = Math.floor(total / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        var sStr = (s < 10 ? "0" : "") + s
        if (h > 0) {
            var mStr = (m < 10 ? "0" : "") + m
            return h + ":" + mStr + ":" + sStr
        }
        return m + ":" + sStr
    }

    function resultMetadata(v) {
        if (!v) return ""
        var parts = []
        var ch = resultChannelName(v)
        if (ch !== "") parts.push(ch)
        var dur = resultDurationText(v)
        if (dur !== "") parts.push(dur)
        if (v.isShort) parts.push("Short")
        return parts.join(" \u2022 ")
    }

    function appendChar(ch) {
        if (query.length >= maxQueryLength) return
        statusNotice = ""
        query = query + ch
    }

    function backspaceChar() {
        if (query.length === 0) return
        statusNotice = ""
        query = query.substring(0, query.length - 1)
    }

    function clearAll() {
        query = ""
        statusNotice = ""
        hasSearched = false
        pendingAutoFocusResults = false
        pendingRestoreIndex = -1
        focusPane = "keypad"
        if (youtubeBackend) youtubeBackend.clearSearch()
    }

    function runSearch() {
        var q = query.trim()
        if (q.length === 0) {
            statusNotice = "Enter a search term before searching."
            return
        }
        statusNotice = ""
        hasSearched = true
        pendingAutoFocusResults = true
        pendingRestoreIndex = -1
        loadingDots = 1
        if (youtubeBackend) youtubeBackend.search(q, 20)
    }

    function activateKey() {
        if (keyRow < 6) {
            var ch = charKeys[keyRow * 6 + keyCol]
            if (ch) appendChar(ch)
        } else {
            var act = actionKeys[Math.min(keyCol, actionKeys.length - 1)]
            if (!act) return
            if (act.id === "space") appendChar(" ")
            else if (act.id === "bksp") backspaceChar()
            else if (act.id === "clear") clearAll()
            else if (act.id === "search") runSearch()
        }
    }

    function focusResultsPane() {
        if (results.length === 0) return
        if (resultsList.currentIndex < 0 || resultsList.currentIndex >= results.length)
            resultsList.currentIndex = 0
        focusPane = "results"
        resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
    }

    function applyRestoredSelection(targetIndex) {
        if (results.length === 0) return
        var idx = Math.max(0, Math.min(targetIndex, results.length - 1))
        resultsList.currentIndex = idx
        resultsList.positionViewAtIndex(idx, ListView.Contain)
        Qt.callLater(function() {
            if (resultsList && resultsList.count > idx) {
                resultsList.currentIndex = idx
                resultsList.positionViewAtIndex(idx, ListView.Contain)
            }
        })
    }

    function openWatchLaterModal() {
        var it = focusedResult
        if (!it) return
        var vid = it.videoId || it.id || ""
        if (vid === "") return
        wlRemoveMode = youtubeBackend ? youtubeBackend.isInWatchLater(vid) : false
        watchLaterModal.open(0)
    }

    function applyWatchLaterAction(action) {
        if (action !== "confirm" || !youtubeBackend) return
        var it = focusedResult
        if (!it) return
        var vid = it.videoId || it.id || ""
        if (vid === "") return
        if (wlRemoveMode) {
            youtubeBackend.removeFromWatchLater(vid)
            statusNotice = "Removed from Watch Later."
        } else {
            youtubeBackend.addToWatchLater(vid, it.title || "", resultChannelName(it))
            statusNotice = "Saved to Watch Later."
        }
    }

    function playSelectedResult() {
        var item = focusedResult
        if (!item) return
        var st = {
            currentIndex: resultsList.currentIndex,
            query: query,
            focusPane: "results",
            keyRow: keyRow,
            keyCol: keyCol,
            fromPlayback: true
        }
        searchRoot.navigateTo("Player.qml", { item: item }, st)
    }

    function exitSearchView() {
        if (youtubeBackend) youtubeBackend.clearSearch()
        goBack()
    }

    Timer {
        interval: 380
        repeat: true
        running: searchRoot.searching
        onTriggered: searchRoot.loadingDots = (searchRoot.loadingDots % 3) + 1
    }

    Connections {
        target: youtubeBackend

        function onSearchResultsLoaded(videos) {
            searchRoot.hasSearched = true
            var list = videos || []
            if (list.length > 0) {
                var idx = (searchRoot.pendingRestoreIndex >= 0) ? searchRoot.pendingRestoreIndex : 0
                searchRoot.pendingRestoreIndex = -1
                searchRoot.applyRestoredSelection(idx)
                if (searchRoot.pendingAutoFocusResults
                        && searchRoot.query.trim() === searchRoot.activeQuery) {
                    searchRoot.focusPane = "results"
                }
            } else {
                searchRoot.pendingRestoreIndex = -1
                searchRoot.focusPane = "keypad"
            }
            searchRoot.pendingAutoFocusResults = false
        }

        function onSearchErrorChanged() {
            if (searchRoot.searchError !== "") {
                searchRoot.pendingAutoFocusResults = false
                searchRoot.pendingRestoreIndex = -1
                if (searchRoot.results.length === 0)
                    searchRoot.focusPane = "keypad"
            }
        }
    }

    Component.onCompleted: {
        if (navListState.keyRow !== undefined)
            keyRow = Math.max(0, Math.min(6, navListState.keyRow))
        if (navListState.keyCol !== undefined)
            keyCol = Math.max(0, Math.min(keyRow < 6 ? 5 : 3, navListState.keyCol))

        if (navListState.query !== undefined && navListState.query !== "") {
            query = navListState.query
            var targetIdx = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            var qTrim = query.trim()
            if (youtubeBackend && youtubeBackend.searchQuery === qTrim && (results.length > 0 || !searching)) {
                hasSearched = (qTrim.length > 0)
                if (results.length > 0) {
                    focusPane = (navListState.focusPane === "results") ? "results" : "keypad"
                    applyRestoredSelection(targetIdx)
                } else {
                    focusPane = "keypad"
                }
            } else if (qTrim.length > 0) {
                hasSearched = true
                pendingRestoreIndex = targetIdx
                pendingAutoFocusResults = (navListState.focusPane === "results")
                if (youtubeBackend) youtubeBackend.search(qTrim, 20)
            }
        } else if (query.trim() !== "") {
            runSearch()
        } else if (youtubeBackend && youtubeBackend.searchQuery !== "") {
            query = youtubeBackend.searchQuery
            hasSearched = !searching
            if (results.length > 0)
                applyRestoredSelection(0)
        }
    }

    focus: true

    Keys.onPressed: function(event) {
        if (watchLaterModal.visible) return

        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back) {
            if (focusPane === "results") {
                focusPane = "keypad"
            } else {
                exitSearchView()
            }
            event.accepted = true
            return
        }

        // Physical keyboard Backspace: edit query when non-empty, otherwise step back
        if (event.key === Qt.Key_Backspace) {
            if (query.length > 0) {
                focusPane = "keypad"
                backspaceChar()
            } else if (focusPane === "results") {
                focusPane = "keypad"
            } else {
                exitSearchView()
            }
            event.accepted = true
            return
        }

        // Space adds a space when editing on the keypad
        if (event.key === Qt.Key_Space && focusPane === "keypad") {
            appendChar(" ")
            event.accepted = true
            return
        }

        // Direct physical keyboard typing (switches to keypad and parks cursor on SEARCH
        // so pressing Enter right after typing launches the search immediately)
        if (event.text && event.text.length === 1
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            var code = event.text.charCodeAt(0)
            var isSearchChar = (code >= 48 && code <= 57)   // 0-9
                            || (code >= 65 && code <= 90)   // A-Z
                            || (code >= 97 && code <= 122)  // a-z
                            || event.text === "-" || event.text === "'"
                            || event.text === "." || event.text === "&"
                            || event.text === ":" || event.text === "+"
                            || event.text === "?" || event.text === "_"
                            || event.text === "/" || event.text === "!"
            if (isSearchChar) {
                focusPane = "keypad"
                appendChar(event.text)
                keyRow = 6
                keyCol = 3
                event.accepted = true
                return
            }
        }

        // Results pane D-pad navigation
        if (focusPane === "results") {
            if (event.key === Qt.Key_Left) {
                focusPane = "keypad"
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                openWatchLaterModal()
                event.accepted = true
            } else if (event.key === Qt.Key_Up && results.length > 0) {
                resultsList.currentIndex = resultsList.currentIndex > 0
                                           ? resultsList.currentIndex - 1
                                           : results.length - 1
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_Down && results.length > 0) {
                resultsList.currentIndex = resultsList.currentIndex < results.length - 1
                                           ? resultsList.currentIndex + 1
                                           : 0
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_PageDown && results.length > 0) {
                resultsList.currentIndex = Math.min(results.length - 1, resultsList.currentIndex + resultsList.visibleRows)
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_PageUp && results.length > 0) {
                resultsList.currentIndex = Math.max(0, resultsList.currentIndex - resultsList.visibleRows)
                resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain)
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                playSelectedResult()
                event.accepted = true
            }
            return
        }

        // Keypad D-pad navigation (6x6 character grid + 1x4 action bar)
        var maxCol = (keyRow < 6) ? 5 : 3
        if (event.key === Qt.Key_Left) {
            if (keyCol > 0) {
                keyCol--
            } else if (results.length > 0) {
                focusResultsPane()
            } else {
                keyCol = maxCol
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Right) {
            if (keyCol < maxCol) {
                keyCol++
            } else if (results.length > 0) {
                focusResultsPane()
            } else {
                keyCol = 0
            }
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
        badgeMode: "youtube"
        sectionTitle: "Search YouTube"
        sectionIcon: "search"
        infoTitle: {
            if (focusedResult) return focusedResult.title || ""
            if (searching) return "Searching YouTube" + ".".repeat(loadingDots)
            if (searchError !== "") return "Search Error"
            if (query !== "") return "Search: \"" + query + "\""
            return "Search YouTube"
        }
        infoSubtitle: {
            if (focusedResult) return searchRoot.resultMetadata(focusedResult)
            if (searching) return activeQuery !== "" ? ("Query: \"" + activeQuery + "\"") : "Fetching videos..."
            if (searchError !== "") return "Unable to complete search"
            if (hasSearched) return results.length + (results.length === 1 ? " Video Found" : " Videos Found")
            return "YouTube On Demand"
        }
        infoDescription: {
            if (statusNotice !== "") return statusNotice
            if (focusedResult) {
                if (focusedResult.description) return focusedResult.description
                return "Press " + hintSelect + " to watch or " + hintBrowse + " to save to Watch Later."
            }
            if (searchError !== "") return searchError
            if (searching) return "Fetching YouTube search results via yt-dlp..."
            if (hasSearched && results.length === 0)
                return "No YouTube videos matched \"" + (activeQuery || query.trim()) + "\". Try another keyword."
            return "Enter keywords with the keypad or keyboard, then choose SEARCH."
        }
        pipImageUrl: focusedResult ? searchRoot.resultThumbUrl(focusedResult) : ""
        footerHint: focusPane === "results"
                    ? (hintSelect + " Watch   " + hintNavigate + " Move   " + hintBack + " Keypad")
                    : (hintSelect + " Key   " + hintNavigate + " Move   " + hintBack + " Back")
        footerRightText: {
            if (searching) return "Searching..."
            if (results.length > 0) {
                if (focusPane === "results")
                    return "Video " + (resultsList.currentIndex + 1) + " of " + results.length
                return results.length + (results.length === 1 ? " Result (\u25BA)" : " Results (\u25BA)")
            }
            return "YouTube Search"
        }

        Item {
            anchors.fill: parent

            readonly property real padX: shell.contentMarginX
            readonly property real padY: Math.round(parent.height * 0.04)
            readonly property real usableW: parent.width - padX * 2
            readonly property real usableH: parent.height - padY * 2
            readonly property real gapW: Math.round(usableW * 0.024)
            readonly property real leftW: Math.round(usableW * 0.44)
            readonly property real rightW: usableW - leftW - gapW

            // LEFT PANE: Query Box + Remote-Friendly On-Screen Keypad
            Item {
                id: keypadPane
                x: parent.padX
                y: parent.padY
                width: parent.leftW
                height: parent.usableH

                // Query input display bar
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
                        anchors.leftMargin: Math.round(parent.height * 0.34)
                        anchors.rightMargin: Math.round(parent.height * 0.34)
                        anchors.verticalCenter: parent.verticalCenter
                        text: searchRoot.query !== ""
                              ? (searchRoot.query + (searchRoot.focusPane === "keypad" ? "_" : ""))
                              : "Type or pick letters..."
                        color: searchRoot.query !== "" ? ComcastTheme.textYellow : "#7FA2D4"
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(parent.height * 0.54))
                        elide: Text.ElideLeft
                    }
                }

                // 6x6 Character Keys (A-Z, 0-9) + 1x4 Action Keys (SPACE, BKSP, CLEAR, SEARCH)
                Item {
                    id: keypadArea
                    anchors.top: queryBox.bottom
                    anchors.topMargin: Math.round(parent.height * 0.032)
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
                            readonly property bool isSel: searchRoot.focusPane === "keypad"
                                                          && searchRoot.keyRow === r
                                                          && searchRoot.keyCol === c

                            x: c * (keypadArea.cellW6 + keypadArea.keyGap)
                            y: r * (keypadArea.cellH + keypadArea.keyGap)
                            width: keypadArea.cellW6
                            height: keypadArea.cellH
                            radius: Math.max(3, Math.round(height * 0.25))
                            border.width: 2
                            border.color: isSel ? ComcastTheme.pillSelRimLight : ComcastTheme.pillRimLight
                            color: isSel ? ComcastTheme.pillFillYellow : ComcastTheme.pillFillBlue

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

                    Repeater {
                        model: searchRoot.actionKeys
                        Rectangle {
                            readonly property bool isSel: searchRoot.focusPane === "keypad"
                                                          && searchRoot.keyRow === 6
                                                          && searchRoot.keyCol === index
                            readonly property bool isSearchBtn: modelData.id === "search"

                            x: index * (keypadArea.cellW4 + keypadArea.keyGap)
                            y: 6 * (keypadArea.cellH + keypadArea.keyGap)
                            width: keypadArea.cellW4
                            height: keypadArea.cellH
                            radius: Math.max(3, Math.round(height * 0.28))
                            border.width: 2
                            border.color: isSel ? ComcastTheme.pillSelRimLight
                                          : (isSearchBtn ? ComcastTheme.textYellow : ComcastTheme.pillRimLight)
                            color: isSel ? ComcastTheme.pillFillYellow
                                   : (isSearchBtn ? "#1F5D99" : "#345E9E")

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 2
                                anchors.rightMargin: 2
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.label
                                color: isSel ? ComcastTheme.textSelectedDark
                                       : (isSearchBtn ? ComcastTheme.textYellow : ComcastTheme.textWhite)
                                font.family: shell.fontNarrow
                                font.bold: true
                                font.pixelSize: Math.max(8, Math.round(parent.height * 0.46))
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 6
                            }
                        }
                    }
                }
            }

            // RIGHT PANE: Loading / Error / Empty State + Scrollable Results List
            Rectangle {
                id: resultsPane
                x: parent.padX + parent.leftW + parent.gapW
                y: parent.padY
                width: parent.rightW
                height: parent.usableH
                radius: Math.max(4, Math.round(shell.stageH * 0.01))
                color: "#0F2652"
                border.width: searchRoot.focusPane === "results" ? 2 : 1
                border.color: searchRoot.focusPane === "results" ? ComcastTheme.textYellow : "#4A73B0"
                clip: true

                // Loading state
                Column {
                    visible: searchRoot.searching
                    anchors.centerIn: parent
                    width: parent.width * 0.86
                    spacing: Math.max(4, Math.round(parent.height * 0.04))

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Searching YouTube" + ".".repeat(searchRoot.loadingDots)
                        color: ComcastTheme.textYellow
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(resultsPane.height * 0.078))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }

                    Text {
                        visible: searchRoot.activeQuery !== ""
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: "\"" + searchRoot.activeQuery + "\""
                        color: ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(9, Math.round(resultsPane.height * 0.062))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }
                }

                // Error state
                Column {
                    visible: !searchRoot.searching && searchRoot.searchError !== "" && searchRoot.results.length === 0
                    anchors.centerIn: parent
                    width: parent.width * 0.86
                    spacing: Math.max(4, Math.round(parent.height * 0.04))

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Search Failed"
                        color: ComcastTheme.textYellow
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(resultsPane.height * 0.078))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: searchRoot.searchError
                        color: ComcastTheme.textWhite
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(9, Math.round(resultsPane.height * 0.060))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Select SEARCH to try again."
                        color: ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(8, Math.round(resultsPane.height * 0.054))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }
                }

                // Initial prompt or empty-results state
                Column {
                    visible: !searchRoot.searching && searchRoot.searchError === "" && searchRoot.results.length === 0
                    anchors.centerIn: parent
                    width: parent.width * 0.84
                    spacing: Math.max(4, Math.round(parent.height * 0.036))

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: searchRoot.hasSearched
                              ? ("No results found for \"" + (searchRoot.activeQuery || searchRoot.query.trim()) + "\".")
                              : "Enter a search query and select SEARCH."
                        color: searchRoot.hasSearched ? ComcastTheme.textYellow : ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(resultsPane.height * 0.070))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }

                    Text {
                        visible: searchRoot.hasSearched
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Try shorter or different keywords."
                        color: ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(9, Math.round(resultsPane.height * 0.056))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }
                }

                // Scrollable Video Results List (Thumbnail + Title + Channel + Duration)
                ListView {
                    id: resultsList
                    visible: !searchRoot.searching && searchRoot.results.length > 0
                    anchors.fill: parent
                    anchors.margins: 2
                    anchors.rightMargin: scrollTrack.visible ? (scrollTrack.width + 4) : 2
                    model: searchRoot.results
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property int visibleRows: height < 170 ? 4 : 5
                    readonly property real rowH: Math.max(28, Math.floor(height / visibleRows))

                    delegate: Item {
                        id: resultRow
                        width: resultsList.width
                        height: resultsList.rowH

                        readonly property bool isSelected: searchRoot.focusPane === "results"
                                                           && resultsList.currentIndex === index
                        readonly property string durationStr: searchRoot.resultDurationText(modelData)
                        readonly property string channelStr: searchRoot.resultChannelName(modelData)
                        readonly property string thumbSrc: searchRoot.resultThumbUrl(modelData)
                        readonly property bool isLiveItem: (modelData && modelData.isLive === true) || durationStr === "LIVE"

                        // Row background
                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            anchors.bottomMargin: 1
                            radius: resultRow.isSelected ? Math.max(3, Math.round(height * 0.14)) : 0
                            border.width: resultRow.isSelected ? Math.max(1, Math.round(height * 0.045)) : 0
                            border.color: resultRow.isSelected ? ComcastTheme.pillSelRimLight : "transparent"
                            color: resultRow.isSelected
                                   ? ComcastTheme.pillFillYellow
                                   : (index % 2 === 0 ? ComcastTheme.listRowEven : ComcastTheme.listRowOdd)
                        }

                        // Subtle separator between unselected rows
                        Rectangle {
                            visible: !resultRow.isSelected
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: ComcastTheme.listDivider
                            opacity: 0.45
                        }

                        // 16:9 Video Thumbnail (solid dark navy surface while loading — no placeholder graphic)
                        Rectangle {
                            id: thumbFrame
                            readonly property real pad: Math.max(3, Math.round(resultRow.height * 0.11))
                            readonly property real thumbH: Math.max(18, resultRow.height - pad * 2)
                            anchors.left: parent.left
                            anchors.leftMargin: Math.max(4, Math.round(resultRow.height * 0.14))
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(Math.round(resultRow.width * 0.28), Math.round(thumbH * 16.0 / 9.0))
                            height: thumbH
                            radius: Math.max(2, Math.round(height * 0.08))
                            color: "#08142B"
                            border.width: 1
                            border.color: resultRow.isSelected ? "#3B3914" : "#436AA5"
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 1
                                source: resultRow.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                            }
                        }

                        // Right of thumbnail: Title (top) + Channel & Duration badge (bottom)
                        Item {
                            anchors.left: thumbFrame.right
                            anchors.leftMargin: Math.max(6, Math.round(resultRow.height * 0.18))
                            anchors.right: parent.right
                            anchors.rightMargin: Math.max(6, Math.round(resultRow.height * 0.18))
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: Math.max(2, Math.round(resultRow.height * 0.10))
                            anchors.bottomMargin: Math.max(2, Math.round(resultRow.height * 0.10))

                            // Title (Line 1)
                            Text {
                                id: titleLabel
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                text: (modelData && modelData.title) ? modelData.title : ""
                                color: resultRow.isSelected ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
                                font.family: shell.fontBold
                                font.bold: true
                                font.pixelSize: Math.max(9, Math.round(resultRow.height * 0.34))
                                elide: Text.ElideRight
                                style: resultRow.isSelected ? Text.Normal : Text.Raised
                                styleColor: ComcastTheme.textShadow
                            }

                            // Duration badge (Bottom-Right)
                            Rectangle {
                                id: durationBadge
                                visible: resultRow.durationStr !== ""
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                width: durText.implicitWidth + Math.max(6, Math.round(resultRow.height * 0.22))
                                height: Math.max(11, Math.round(resultRow.height * 0.34))
                                radius: Math.max(2, Math.round(height * 0.22))
                                color: resultRow.isLiveItem
                                       ? ComcastTheme.badgeRed
                                       : (resultRow.isSelected ? "#1F3B6E" : "#122952")
                                border.width: 1
                                border.color: resultRow.isLiveItem
                                              ? ComcastTheme.badgeRedLight
                                              : (resultRow.isSelected ? "#11151C" : "#5D84BD")

                                Text {
                                    id: durText
                                    anchors.centerIn: parent
                                    text: resultRow.durationStr
                                    color: ComcastTheme.textWhite
                                    font.family: shell.fontNarrow
                                    font.bold: true
                                    font.pixelSize: Math.max(7, Math.round(resultRow.height * 0.24))
                                }
                            }

                            // Channel name (Bottom-Left)
                            Text {
                                anchors.left: parent.left
                                anchors.right: durationBadge.visible ? durationBadge.left : parent.right
                                anchors.rightMargin: durationBadge.visible ? Math.max(4, Math.round(resultRow.height * 0.14)) : 0
                                anchors.bottom: parent.bottom
                                text: resultRow.channelStr
                                color: resultRow.isSelected ? "#263142" : ComcastTheme.textMuted
                                font.family: shell.fontBold
                                font.bold: true
                                font.pixelSize: Math.max(8, Math.round(resultRow.height * 0.27))
                                elide: Text.ElideRight
                                style: resultRow.isSelected ? Text.Normal : Text.Raised
                                styleColor: ComcastTheme.textShadow
                            }
                        }
                    }
                }

                // Compact Comcast scroll indicator track when results overflow
                Rectangle {
                    id: scrollTrack
                    visible: !searchRoot.searching && searchRoot.results.length > resultsList.visibleRows
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: 3
                    width: Math.max(4, Math.round(resultsPane.width * 0.014))
                    radius: width / 2
                    color: "#0A1B3D"

                    Rectangle {
                        width: parent.width
                        radius: width / 2
                        color: searchRoot.focusPane === "results" ? ComcastTheme.textYellow : "#5B83BD"
                        height: Math.max(12, Math.round(parent.height * Math.min(1.0, resultsList.visibleRows / Math.max(1, searchRoot.results.length))))
                        y: {
                            var maxIdx = Math.max(1, searchRoot.results.length - 1)
                            var curIdx = Math.max(0, Math.min(resultsList.currentIndex, maxIdx))
                            return Math.round((parent.height - height) * (curIdx / maxIdx))
                        }
                    }
                }
            }
        }
    }

    ComcastModal {
        id: watchLaterModal
        anchors.fill: parent
        title: searchRoot.wlRemoveMode ? "Remove from Watch Later?" : "Save to Watch Later?"
        subtitle: searchRoot.focusedResult ? searchRoot.resultChannelName(searchRoot.focusedResult) : ""
        bodyText: searchRoot.focusedResult ? (searchRoot.focusedResult.title || "") : ""
        buttons: [
            { label: searchRoot.wlRemoveMode ? "Remove" : "Save Video", action: "confirm" },
            { label: "Cancel", action: "cancel" }
        ]
        onClosed: searchRoot.forceActiveFocus()
        onActivated: function(action) { searchRoot.applyWatchLaterAction(action) }
    }
}
