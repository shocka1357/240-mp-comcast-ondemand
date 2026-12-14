import QtQuick
import "../../plex/components"

// Comcast On Demand YouTube Video List — serves Subscriptions feed ("feed"),
// a single channel's videos ("channel"), a curated playlist ("playlist"),
// Watch Later ("watchlater"), and Watch History ("history").
// Right arrow opens the Comcast Watch Later save/remove modal.
FocusScope {
    id: itemsRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string mode: navParams.mode || "feed"
    property string channelId: navParams.channelId || ""
    property string channelName: navParams.channelName || ""
    property string playlistId: navParams.playlistId || ""
    property string playlistName: navParams.playlistName || ""

    property var items: []
    property bool isLoading: false
    property string errorMessage: ""

    // Header Play All / Shuffle pills for playlists with > 1 video
    readonly property bool showQueueActions: mode === "playlist" && items.length > 1
    readonly property var headerActions: showQueueActions
        ? [{ action: "play_all", label: "Play All" },
           { action: "shuffle",  label: "Shuffle" }]
        : []

    property string focusZone: "list"    // "actions" | "list"
    property int actionIndex: 0

    // Watch-later modal state
    property bool wlRemoveMode: false

    readonly property string sectionLabel: mode === "feed" ? "Subscriptions"
                                           : mode === "watchlater" ? "Watch Later"
                                           : mode === "history" ? "History"
                                           : mode === "playlist" ? (playlistName || "Playlist")
                                           : (channelName || "Channel")

    readonly property var focusedVideo: (focusZone === "list" && itemList.currentIndex >= 0 && itemList.currentIndex < items.length)
                                        ? items[itemList.currentIndex] : null

    function formatPublishedDate(iso) {
        if (!iso) return ""
        var d = new Date(iso)
        if (isNaN(d.getTime())) return ""
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return months[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear()
    }

    function videoMetadata(v) {
        if (!v) return ""
        var parts = []
        if (v.channelName) parts.push(v.channelName)
        var dt = formatPublishedDate(v.publishedAt)
        if (dt !== "") parts.push(dt)
        if (v.isShort) parts.push("Short")
        return parts.join(" \u2022 ")
    }

    function restoreListIndex() {
        if (items.length === 0) return
        var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
        itemList.currentIndex = Math.max(0, Math.min(restore, items.length - 1))
        itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
    }

    function openWatchLaterModal() {
        var it = focusedVideo
        if (!it || !it.videoId) return
        wlRemoveMode = (mode === "watchlater") || youtubeBackend.isInWatchLater(it.videoId)
        watchLaterModal.open(0)
    }

    function applyWatchLaterAction(action) {
        if (action !== "confirm") return
        var it = focusedVideo
        if (!it || !it.videoId) return
        if (wlRemoveMode) {
            youtubeBackend.removeFromWatchLater(it.videoId)
            if (mode === "watchlater") {
                var idx = itemList.currentIndex
                items = youtubeBackend.getWatchLater()
                if (items.length > 0)
                    itemList.currentIndex = Math.min(idx, items.length - 1)
            }
        } else {
            youtubeBackend.addToWatchLater(it.videoId, it.title || "", it.channelName || "")
        }
    }

    // Hide Shorts from feed/channel lists when the "Display Shorts" toggle is off.
    function filterShorts(videos) {
        var raw = appCore ? appCore.get_setting(moduleRoot.moduleId, "display_shorts") : true
        var showShorts = (raw === undefined || raw === null) ? true
                         : (raw === true || raw === "ON")
        if (showShorts) return videos
        return videos.filter(function(v) { return !v.isShort })
    }

    function activateHeaderAction(act) {
        if (!act) return
        navigateTo("Player.qml", {
            queueItems: itemsRoot.items,
            shuffle: act.action === "shuffle"
        }, { currentIndex: itemList.currentIndex })
    }

    function playFocusedVideo() {
        var v = focusedVideo
        if (!v) return
        var playerParams = { item: v }
        if (mode === "playlist") {
            playerParams.playlistItems = itemsRoot.items
            playerParams.playlistIndex = itemList.currentIndex
            playerParams.backRowOffset = 0
        }
        navigateTo("Player.qml", playerParams, { currentIndex: itemList.currentIndex })
    }

    Component.onCompleted: {
        if (mode === "watchlater") {
            items = youtubeBackend.getWatchLater() || []
            restoreListIndex()
        } else if (mode === "history") {
            items = youtubeBackend.getHistory() || []
            restoreListIndex()
        } else {
            isLoading = true
            errorMessage = ""
            if (mode === "feed")
                youtubeBackend.load_subscriptions_feed()
            else if (mode === "playlist")
                youtubeBackend.load_playlist_videos(playlistId)
            else
                youtubeBackend.load_channel_videos(channelId)
        }
    }

    Connections {
        target: youtubeBackend

        function onSubscriptionsFeedLoaded(videos) {
            if (itemsRoot.mode !== "feed") return
            itemsRoot.isLoading = false
            itemsRoot.items = itemsRoot.filterShorts(videos || [])
            itemsRoot.restoreListIndex()
        }

        function onChannelVideosLoaded(loadedChannelId, videos) {
            if (itemsRoot.mode !== "channel" || loadedChannelId !== itemsRoot.channelId) return
            itemsRoot.isLoading = false
            itemsRoot.items = itemsRoot.filterShorts(videos || [])
            itemsRoot.restoreListIndex()
        }

        function onPlaylistVideosLoaded(loadedPlaylistId, videos) {
            if (itemsRoot.mode !== "playlist" || loadedPlaylistId !== itemsRoot.playlistId) return
            itemsRoot.isLoading = false
            itemsRoot.items = itemsRoot.filterShorts(videos || [])
            itemsRoot.restoreListIndex()
        }

        function onErrorOccurred(msg) {
            if (itemsRoot.mode !== "feed" && itemsRoot.mode !== "channel" && itemsRoot.mode !== "playlist")
                return
            itemsRoot.isLoading = false
            itemsRoot.errorMessage = msg
        }
    }

    focus: true
    Keys.onPressed: function(event) {
        if (watchLaterModal.visible) return

        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
            return
        }

        if (focusZone === "actions") {
            if (event.key === Qt.Key_Left) {
                actionIndex = (actionIndex - 1 + headerActions.length) % headerActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                actionIndex = (actionIndex + 1) % headerActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                if (items.length > 0) focusZone = "list"
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                activateHeaderAction(headerActions[actionIndex])
                event.accepted = true
            }
            return
        }

        if (event.key === Qt.Key_Up) {
            if (items.length === 0) return
            if (itemList.currentIndex > 0) {
                itemList.currentIndex--
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            } else if (headerActions.length > 0) {
                focusZone = "actions"
            } else {
                itemList.currentIndex = items.length - 1
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (items.length === 0) return
            if (itemList.currentIndex < items.length - 1) {
                itemList.currentIndex++
            } else if (headerActions.length > 0) {
                focusZone = "actions"
                event.accepted = true
                return
            } else {
                itemList.currentIndex = 0
            }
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
        } else if (event.key === Qt.Key_Right) {
            openWatchLaterModal()
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            playFocusedVideo()
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        badgeMode: "youtube"
        sectionTitle: itemsRoot.sectionLabel
        sectionIcon: "youtube"
        infoTitle: {
            if (focusZone === "actions" && headerActions[actionIndex])
                return headerActions[actionIndex].label + " \u2022 " + sectionLabel
            if (focusedVideo) return focusedVideo.title || ""
            if (errorMessage !== "") return "Unable to Load"
            if (isLoading) return "Loading..."
            return sectionLabel
        }
        infoSubtitle: focusedVideo ? itemsRoot.videoMetadata(focusedVideo) : ""
        infoDescription: {
            if (focusZone === "actions")
                return "Play or shuffle all " + items.length + " videos in this YouTube playlist."
            if (focusedVideo) {
                if (focusedVideo.description) return focusedVideo.description
                return "Press Select to watch or Right to " + (mode === "watchlater" ? "remove from Watch Later." : "save to Watch Later.")
            }
            if (errorMessage !== "") return errorMessage
            if (isLoading) return "Fetching YouTube videos..."
            return "No videos found in this list."
        }
        pipImageUrl: focusedVideo ? (focusedVideo.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Watch   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.browse || "[\u25C4\u25BA]") + (mode === "watchlater" ? " Remove   " : " Save   ")
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: items.length > 0
                         ? ("Video " + (itemList.currentIndex + 1) + " of " + items.length)
                         : ""

        Item {
            anchors.fill: parent

            // Optional Play All / Shuffle header strip for playlists
            Row {
                id: actionBar
                visible: itemsRoot.headerActions.length > 0
                x: shell.contentMarginX
                y: Math.round(parent.height * 0.036)
                spacing: Math.round(parent.width * 0.016)
                height: visible ? Math.round(parent.height * 0.135) : 0

                Repeater {
                    model: itemsRoot.headerActions
                    ComcastPill {
                        width: Math.round((shell.stageW - shell.contentMarginX * 2 - actionBar.spacing * (itemsRoot.headerActions.length - 1)) / 2)
                        height: actionBar.height
                        text: modelData.label
                        selected: itemsRoot.focusZone === "actions" && itemsRoot.actionIndex === index
                        fontPixelSize: Math.max(10, Math.round(height * 0.45))
                    }
                }
            }

            // Loading / Empty / Error status
            Text {
                visible: itemsRoot.isLoading || itemsRoot.errorMessage !== "" || itemsRoot.items.length === 0
                anchors.centerIn: parent
                width: parent.width * 0.78
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: itemsRoot.isLoading ? "Loading YouTube videos..."
                      : (itemsRoot.errorMessage !== "" ? itemsRoot.errorMessage : "No videos found.")
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.082))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            readonly property real listTopY: actionBar.visible
                                             ? (actionBar.y + actionBar.height + Math.round(parent.height * 0.025))
                                             : Math.round(parent.height * 0.036)
            readonly property real bottomReserve: Math.round(parent.height * 0.115)

            Rectangle {
                visible: !itemsRoot.isLoading && itemsRoot.items.length > 0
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
                    model: itemsRoot.items
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / (actionBar.visible ? 5 : 6)))

                    delegate: ComcastListRow {
                        width: itemList.width
                        height: itemList.rowH
                        rowIndex: index
                        title: modelData.title || ""
                        rightText: itemsRoot.mode === "channel"
                                   ? itemsRoot.formatPublishedDate(modelData.publishedAt)
                                   : (modelData.channelName || "")
                        badgeText: modelData.isShort ? "SHORT" : ""
                        selected: itemsRoot.focusZone === "list" && itemList.currentIndex === index
                    }
                }
            }

            // Bottom "More ▼ Choices" scroll indicator
            Row {
                visible: !itemsRoot.isLoading && itemsRoot.items.length > (actionBar.visible ? 5 : 6)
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

    ComcastModal {
        id: watchLaterModal
        anchors.fill: parent
        title: itemsRoot.wlRemoveMode ? "Remove from Watch Later?" : "Save to Watch Later?"
        subtitle: itemsRoot.focusedVideo ? (itemsRoot.focusedVideo.channelName || "") : ""
        bodyText: itemsRoot.focusedVideo ? (itemsRoot.focusedVideo.title || "") : ""
        buttons: [
            { label: itemsRoot.wlRemoveMode ? "Remove" : "Save Video", action: "confirm" },
            { label: "Cancel", action: "cancel" }
        ]
        onClosed: itemsRoot.forceActiveFocus()
        onActivated: function(action) { itemsRoot.applyWatchLaterAction(action) }
    }
}
