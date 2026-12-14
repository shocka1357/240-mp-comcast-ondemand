import QtQuick
import "../../plex/components"

// Comcast On Demand YouTube Channels directory with A–Z quick-jump sidebar
// and live latest-video PiP preview.
FocusScope {
    id: channelsRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var items: []
    property bool isLoading: false
    property string errorMessage: ""

    property bool letterNavActive: false
    property var letterIndex: []

    readonly property var focusedChannel: (!letterNavActive && itemList.currentIndex >= 0 && itemList.currentIndex < items.length)
                                          ? items[itemList.currentIndex]
                                          : (itemList.currentIndex >= 0 && itemList.currentIndex < items.length ? items[itemList.currentIndex] : null)

    function sortKey(title) {
        var t = (title || "").toLowerCase()
        var articles = ["the ", "a ", "an "]
        for (var i = 0; i < articles.length; i++) {
            if (t.indexOf(articles[i]) === 0) { t = t.substring(articles[i].length); break }
        }
        var ch = t.charAt(0).toUpperCase()
        return (ch >= 'A' && ch <= 'Z') ? ch : '#'
    }

    function buildLetterIndex(itemArr) {
        var seen = {}
        var result = []
        for (var i = 0; i < itemArr.length; i++) {
            var letter = sortKey(itemArr[i].title || "")
            if (!seen[letter]) {
                seen[letter] = true
                result.push({ letter: letter, firstIndex: i })
            }
        }
        result.sort(function(a, b) {
            if (a.letter === '#') return -1
            if (b.letter === '#') return 1
            return a.letter < b.letter ? -1 : 1
        })
        return result
    }

    function syncLetterToItem() {
        if (letterIndex.length === 0 || items.length === 0) return
        var curLetter = sortKey((items[itemList.currentIndex] && items[itemList.currentIndex].title) || "")
        for (var i = 0; i < letterIndex.length; i++) {
            if (letterIndex[i].letter === curLetter) {
                letterList.currentIndex = i
                letterList.positionViewAtIndex(i, ListView.Contain)
                break
            }
        }
    }

    Component.onCompleted: {
        isLoading = true
        errorMessage = ""
        youtubeBackend.load_channels()
    }

    Connections {
        target: youtubeBackend

        function onChannelsLoaded(channels) {
            channelsRoot.isLoading = false
            channelsRoot.items = channels || []
            channelsRoot.letterIndex = channelsRoot.buildLetterIndex(channelsRoot.items)
            if (channelsRoot.items.length > 0) {
                var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
                itemList.currentIndex = Math.max(0, Math.min(restore, channelsRoot.items.length - 1))
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
                channelsRoot.syncLetterToItem()
            }
        }

        function onErrorOccurred(msg) {
            channelsRoot.isLoading = false
            channelsRoot.errorMessage = msg
        }
    }

    focus: true
    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            if (letterNavActive) {
                letterNavActive = false
            } else {
                goBack()
            }
            event.accepted = true
            return
        }

        if (letterNavActive) {
            if (event.key === Qt.Key_Up && letterIndex.length > 0) {
                letterList.currentIndex = (letterList.currentIndex - 1 + letterIndex.length) % letterIndex.length
                letterList.positionViewAtIndex(letterList.currentIndex, ListView.Contain)
                itemList.currentIndex = letterIndex[letterList.currentIndex].firstIndex
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Beginning)
                event.accepted = true
            } else if (event.key === Qt.Key_Down && letterIndex.length > 0) {
                letterList.currentIndex = (letterList.currentIndex + 1) % letterIndex.length
                letterList.positionViewAtIndex(letterList.currentIndex, ListView.Contain)
                itemList.currentIndex = letterIndex[letterList.currentIndex].firstIndex
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Beginning)
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                letterNavActive = false
                event.accepted = true
            }
            return
        }

        if (event.key === Qt.Key_Up) {
            if (items.length === 0) return
            itemList.currentIndex = itemList.currentIndex > 0 ? itemList.currentIndex - 1 : items.length - 1
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (items.length === 0) return
            itemList.currentIndex = itemList.currentIndex < items.length - 1 ? itemList.currentIndex + 1 : 0
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_PageDown && items.length > 0) {
            itemList.currentIndex = Math.min(items.length - 1, itemList.currentIndex + 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_PageUp && items.length > 0) {
            itemList.currentIndex = Math.max(0, itemList.currentIndex - 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_Right && letterIndex.length > 0) {
            syncLetterToItem()
            letterNavActive = true
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var item = items[itemList.currentIndex]
            if (!item) return
            channelsRoot.navigateTo("Subscriptions.qml", {
                mode: "channel",
                channelId: item.channelId,
                channelName: item.title
            }, { currentIndex: itemList.currentIndex })
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        badgeMode: "youtube"
        sectionTitle: "Channels"
        sectionIcon: "youtube"
        infoTitle: focusedChannel ? (focusedChannel.title || "") : (isLoading ? "Loading..." : "YouTube Channels")
        infoSubtitle: focusedChannel && focusedChannel.videoCount > 0
                      ? (focusedChannel.videoCount + (focusedChannel.videoCount === 1 ? " Recent Video" : " Recent Videos"))
                      : ""
        infoDescription: {
            if (focusedChannel && focusedChannel.latestTitle)
                return "Latest: " + focusedChannel.latestTitle
            if (focusedChannel)
                return "Select to browse recent uploads from " + focusedChannel.title + "."
            if (errorMessage !== "") return errorMessage
            if (isLoading) return "Loading subscribed YouTube channels..."
            return "No channels found."
        }
        pipImageUrl: focusedChannel ? (focusedChannel.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Open   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (letterIndex.length > 0 ? ((root.hints.browse || "[\u25C4\u25BA]") + " A\u2013Z   ") : "")
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: items.length > 0
                         ? ("Channel " + (itemList.currentIndex + 1) + " of " + items.length)
                         : ""

        Item {
            anchors.fill: parent

            Text {
                visible: channelsRoot.isLoading || channelsRoot.errorMessage !== "" || channelsRoot.items.length === 0
                anchors.centerIn: parent
                width: parent.width * 0.78
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: channelsRoot.isLoading ? "Loading YouTube channels..."
                      : (channelsRoot.errorMessage !== "" ? channelsRoot.errorMessage : "No channels found.")
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.082))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            readonly property real listTopY: Math.round(parent.height * 0.036)
            readonly property real bottomReserve: Math.round(parent.height * 0.115)
            readonly property real letterSidebarW: channelsRoot.letterIndex.length > 0
                                                   ? Math.round(parent.width * 0.056) : 0

            Rectangle {
                visible: !channelsRoot.isLoading && channelsRoot.items.length > 0
                x: shell.contentMarginX
                y: parent.listTopY
                width: parent.width - shell.contentMarginX * 2 - (parent.letterSidebarW > 0 ? parent.letterSidebarW + Math.round(parent.width * 0.014) : 0)
                height: parent.height - parent.listTopY - parent.bottomReserve
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: "#0F2652"
                border.width: 1
                border.color: "#436AA5"
                clip: true

                ListView {
                    id: itemList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: channelsRoot.items
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / 6))

                    delegate: ComcastListRow {
                        width: itemList.width
                        height: itemList.rowH
                        rowIndex: index
                        title: modelData.title || ""
                        rightText: modelData.videoCount > 0
                                   ? (modelData.videoCount + (modelData.videoCount === 1 ? " Video" : " Videos"))
                                   : ""
                        selected: !channelsRoot.letterNavActive && itemList.currentIndex === index
                    }
                }
            }

            // A-Z Quick-Jump Sidebar
            Rectangle {
                visible: !channelsRoot.isLoading && channelsRoot.letterIndex.length > 0
                x: parent.width - shell.contentMarginX - parent.letterSidebarW
                y: parent.listTopY
                width: parent.letterSidebarW
                height: parent.height - parent.listTopY - parent.bottomReserve
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: channelsRoot.letterNavActive ? "#1D4282" : "#0F2652"
                border.width: 1
                border.color: channelsRoot.letterNavActive ? ComcastTheme.textYellow : "#436AA5"
                clip: true

                ListView {
                    id: letterList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: channelsRoot.letterIndex
                    clip: true

                    delegate: Item {
                        width: letterList.width
                        height: Math.max(16, Math.floor(letterList.height / Math.min(10, Math.max(1, channelsRoot.letterIndex.length))))

                        Rectangle {
                            anchors.fill: parent
                            radius: 2
                            color: ComcastTheme.pillFillYellow
                            visible: letterList.currentIndex === index && channelsRoot.letterNavActive
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.letter
                            color: (letterList.currentIndex === index && channelsRoot.letterNavActive)
                                   ? ComcastTheme.textSelectedDark
                                   : (letterList.currentIndex === index ? ComcastTheme.textYellow : ComcastTheme.textWhite)
                            font.family: shell.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(9, Math.round(height * 0.62))
                        }
                    }
                }
            }

            // Bottom "More ▼ Choices" scroll indicator
            Row {
                visible: !channelsRoot.isLoading && channelsRoot.items.length > 6
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.024)
                spacing: Math.round(parent.width * 0.012)

                Text {
                    visible: !itemList.atYBeginning
                    text: "\u25B2"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    text: "More"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.072))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    visible: !itemList.atYEnd
                    text: "\u25BC"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    text: "Choices"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.072))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
            }
        }
    }
}
