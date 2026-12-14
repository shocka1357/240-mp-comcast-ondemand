import QtQuick
import "../../plex/components"

// Comcast On Demand YouTube Playlists directory (in user curation order).
FocusScope {
    id: playlistsRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var items: []
    property bool isLoading: false
    property string errorMessage: ""

    readonly property var focusedPlaylist: (itemList.currentIndex >= 0 && itemList.currentIndex < items.length)
                                           ? items[itemList.currentIndex] : null

    Component.onCompleted: {
        isLoading = true
        errorMessage = ""
        youtubeBackend.load_playlists()
    }

    Connections {
        target: youtubeBackend

        function onPlaylistsLoaded(playlists) {
            playlistsRoot.isLoading = false
            playlistsRoot.items = playlists || []
            if (playlistsRoot.items.length > 0) {
                var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
                itemList.currentIndex = Math.max(0, Math.min(restore, playlistsRoot.items.length - 1))
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            }
        }

        function onErrorOccurred(msg) {
            playlistsRoot.isLoading = false
            playlistsRoot.errorMessage = msg
        }
    }

    focus: true
    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        } else if (event.key === Qt.Key_Up) {
            if (items.length === 0) return
            itemList.currentIndex = itemList.currentIndex > 0 ? itemList.currentIndex - 1 : items.length - 1
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (items.length === 0) return
            itemList.currentIndex = itemList.currentIndex < items.length - 1 ? itemList.currentIndex + 1 : 0
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_PageDown && items.length > 0) {
            itemList.currentIndex = Math.min(items.length - 1, itemList.currentIndex + 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_PageUp && items.length > 0) {
            itemList.currentIndex = Math.max(0, itemList.currentIndex - 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var item = items[itemList.currentIndex]
            if (!item) return
            playlistsRoot.navigateTo("Subscriptions.qml", {
                mode: "playlist",
                playlistId: item.playlistId,
                playlistName: item.title
            }, { currentIndex: itemList.currentIndex })
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        badgeMode: "youtube"
        sectionTitle: "Playlists"
        sectionIcon: "folder"
        infoTitle: focusedPlaylist ? (focusedPlaylist.title || "") : (isLoading ? "Loading..." : "YouTube Playlists")
        infoSubtitle: focusedPlaylist && focusedPlaylist.videoCount > 0
                      ? (focusedPlaylist.videoCount + (focusedPlaylist.videoCount === 1 ? " Video" : " Videos"))
                      : ""
        infoDescription: {
            if (focusedPlaylist && focusedPlaylist.latestTitle)
                return "Starts with: " + focusedPlaylist.latestTitle
            if (focusedPlaylist)
                return "Select to browse, play all, or shuffle this YouTube playlist."
            if (errorMessage !== "") return errorMessage
            if (isLoading) return "Fetching YouTube playlists..."
            return "No playlists found."
        }
        pipImageUrl: focusedPlaylist ? (focusedPlaylist.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Open   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: items.length > 0
                         ? ("Playlist " + (itemList.currentIndex + 1) + " of " + items.length)
                         : ""

        Item {
            anchors.fill: parent

            Text {
                visible: playlistsRoot.isLoading || playlistsRoot.errorMessage !== "" || playlistsRoot.items.length === 0
                anchors.centerIn: parent
                width: parent.width * 0.78
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: playlistsRoot.isLoading ? "Loading YouTube playlists..."
                      : (playlistsRoot.errorMessage !== "" ? playlistsRoot.errorMessage : "No playlists found.")
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.082))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            readonly property real listTopY: Math.round(parent.height * 0.036)
            readonly property real bottomReserve: Math.round(parent.height * 0.115)

            Rectangle {
                visible: !playlistsRoot.isLoading && playlistsRoot.items.length > 0
                x: shell.contentMarginX
                y: parent.listTopY
                width: parent.width - shell.contentMarginX * 2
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
                    model: playlistsRoot.items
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
                        selected: itemList.currentIndex === index
                    }
                }
            }

            Row {
                visible: !playlistsRoot.isLoading && playlistsRoot.items.length > 6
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
