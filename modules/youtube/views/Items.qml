import QtQuick
import "../../plex/components"

// Comcast On Demand YouTube Hub — 2-column flat pill menu for Search,
// Subscriptions, Channels, Playlists, Watch Later, History, and YouTube Settings.
FocusScope {
    id: itemsRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal openShellView(string path, var params)
    signal goBack()

    property var menuPills: []
    property string errorMessage: ""
    property string pipPreviewUrl: ""
    property string pipPreviewTitle: ""
    property string pipPreviewSub: ""
    property int channelCount: 0
    property int playlistCount: 0

    readonly property var focusedPill: pillGrid.currentItem

    function buildMenu() {
        var subsStatus = youtubeBackend.check_subscriptions()
        var plStatus = youtubeBackend.check_playlists()
        channelCount = subsStatus.channelCount || 0
        playlistCount = plStatus.playlistCount || 0

        var watchLater = youtubeBackend.getWatchLater() || []
        var history = youtubeBackend.getHistory() || []

        if (watchLater.length > 0 && watchLater[0].thumbUrl) {
            pipPreviewUrl = watchLater[0].thumbUrl
            pipPreviewTitle = watchLater[0].title || ""
            pipPreviewSub = watchLater[0].channelName || "Watch Later"
        } else if (history.length > 0 && history[0].thumbUrl) {
            pipPreviewUrl = history[0].thumbUrl
            pipPreviewTitle = history[0].title || ""
            pipPreviewSub = history[0].channelName || "Recently Watched"
        }

        if (!subsStatus.ok && !plStatus.ok && watchLater.length === 0 && history.length === 0) {
            if (subsStatus.fileExists)
                errorMessage = subsStatus.error
            else if (plStatus.fileExists)
                errorMessage = plStatus.error
            else
                errorMessage = ""
        } else {
            errorMessage = ""
        }

        var pills = []
        pills.push({
            id: "search",
            label: "Search YouTube",
            description: "Search YouTube videos by keyword and watch them On Demand."
        })
        if (subsStatus.ok) {
            pills.push({
                id: "subscriptions",
                label: "Subscriptions",
                description: "Watch the newest uploads across " + channelCount + (channelCount === 1 ? " subscribed channel." : " subscribed channels.")
            })
            pills.push({
                id: "channels",
                label: "Channels",
                description: "Browse your subscribed YouTube channels alphabetically with A\u2013Z jump."
            })
        }
        if (plStatus.ok) {
            pills.push({
                id: "playlists",
                label: "Playlists",
                description: "Play or shuffle " + playlistCount + (playlistCount === 1 ? " curated YouTube playlist." : " curated YouTube playlists.")
            })
        }
        if (watchLater.length > 0) {
            pills.push({
                id: "watchlater",
                label: "Watch Later",
                description: "View " + watchLater.length + (watchLater.length === 1 ? " video saved to watch later." : " videos saved to watch later.")
            })
        }
        if (history.length > 0) {
            pills.push({
                id: "history",
                label: "History",
                description: "Resume or replay " + history.length + (history.length === 1 ? " recently watched video." : " recently watched videos.")
            })
        }
        pills.push({
            id: "settings",
            label: "YouTube Settings",
            description: "Configure playback resolution (480p/720p/1080p), resume prompt, autoplay, and Shorts."
        })
        pills.push({
            id: "back",
            label: "Back to On Demand",
            description: "Return to the Comcast On Demand main menu."
        })

        menuPills = pills
        if (pills.length > 0) {
            var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            if (navListState.itemId)
                pillGrid.selectById(navListState.itemId, restore)
            else
                pillGrid.currentIndex = Math.max(0, Math.min(restore, pills.length - 1))
        }
    }

    function activatePill(item, idx) {
        if (!item) return
        var state = { currentIndex: idx, itemId: item.id || "" }
        if (item.id === "search") {
            navigateTo("Search.qml", {}, state)
        } else if (item.id === "subscriptions") {
            navigateTo("Subscriptions.qml", { mode: "feed" }, state)
        } else if (item.id === "channels") {
            navigateTo("Channels.qml", {}, state)
        } else if (item.id === "playlists") {
            navigateTo("Playlists.qml", {}, state)
        } else if (item.id === "watchlater") {
            navigateTo("Subscriptions.qml", { mode: "watchlater" }, state)
        } else if (item.id === "history") {
            navigateTo("Subscriptions.qml", { mode: "history" }, state)
        } else if (item.id === "settings") {
            openShellView("views/ModuleSettings.qml", { moduleId: "com.240mp.youtube" })
        } else if (item.id === "back") {
            goBack()
        }
    }

    Component.onCompleted: buildMenu()

    focus: true
    Keys.onPressed: function(event) {
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        badgeMode: "youtube"
        sectionTitle: "YouTube"
        sectionIcon: "youtube"
        infoTitle: itemsRoot.focusedPill ? itemsRoot.focusedPill.label : "YouTube On Demand"
        infoSubtitle: (channelCount > 0 || playlistCount > 0)
                      ? ((channelCount > 0 ? (channelCount + (channelCount === 1 ? " Channel" : " Channels")) : "")
                         + (channelCount > 0 && playlistCount > 0 ? " \u2022 " : "")
                         + (playlistCount > 0 ? (playlistCount + (playlistCount === 1 ? " Playlist" : " Playlists")) : ""))
                      : (itemsRoot.errorMessage !== "" ? "Search Ready \u2022 Check Data Directory Files" : "Search & Watch On Demand")
        infoDescription: itemsRoot.focusedPill
                         ? itemsRoot.focusedPill.description
                         : (itemsRoot.errorMessage !== "" ? itemsRoot.errorMessage : "Watch YouTube On Demand.")
        pipImageUrl: itemsRoot.pipPreviewUrl
        pipCaptionTitle: itemsRoot.pipPreviewTitle
        pipCaptionSubtitle: itemsRoot.pipPreviewSub
        pipShowCaption: itemsRoot.pipPreviewTitle !== ""
        footerHint: (root.hints.select || "[ENTER]") + " Select   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: "YouTube On Demand"

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: itemsRoot.menuPills
            onItemActivated: function(item, idx) { itemsRoot.activatePill(item, idx) }
        }
    }
}
