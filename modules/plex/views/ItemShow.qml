import QtQuick
import Components
import "../components"

// Comcast On Demand TV Series screen — Watch/Resume Next Episode, Shuffle Episodes,
// More Info, Extras, NFC Writer, and Season glossy pills.
FocusScope {
    id: showRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var item: navParams.item || ({})
    property string libraryName: navParams.libraryName || "TV Shows"

    property var seasons: []
    property var extras: []
    property bool isLoading: false
    property bool playOnLoad: false
    property bool waitingForOnDeck: false

    readonly property bool hasExtras: extras.length > 0
    readonly property bool resumeAvailable: (item.viewOffset || 0) > 0

    readonly property var gridPills: {
        var pills = []
        pills.push({
            id: "watch_next",
            label: resumeAvailable ? "Resume Next Episode" : "Watch Next Episode",
            description: "Jump right into your next unwatched or in-progress episode."
        })
        pills.push({
            id: "shuffle",
            label: "Shuffle Episodes",
            description: "Play random episodes from " + (item.title || "this series") + " in jukebox mode."
        })
        for (var i = 0; i < seasons.length; i++) {
            var s = seasons[i]
            var remaining = (s.leafCount || 0) - (s.viewedLeafCount || 0)
            var badge = ""
            if (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.showWatchedIndicators && remaining > 0)
                badge = remaining + " left"
            else if (s.leafCount > 0)
                badge = s.leafCount + " Eps"
            pills.push({
                id: "season",
                label: s.title || ("Season " + (s.index || (i + 1))),
                value: badge,
                season: s,
                description: (s.summary && s.summary !== "")
                             ? s.summary
                             : ("Browse episodes in " + (s.title || "this season") + ".")
            })
        }
        pills.push({
            id: "more_info",
            label: "More Info",
            description: "View full series synopsis, network, cast, and genres."
        })
        if (hasExtras) {
            pills.push({
                id: "extras",
                label: "Extras (" + extras.length + ")",
                description: "Watch trailers and bonus clips for this series."
            })
        }
        if (cardWriter.available) {
            pills.push({
                id: "write_nfc",
                label: "Write NFC Card",
                description: "Write a physical NFC card for this TV series."
            })
        }
        return pills
    }

    function startPlayFallback() {
        if (seasons.length === 0) return
        var targetSeason = null
        for (var i = 0; i < seasons.length; i++) {
            if ((seasons[i].viewedLeafCount || 0) < (seasons[i].leafCount || 0)) {
                targetSeason = seasons[i]; break
            }
        }
        if (!targetSeason) targetSeason = seasons[0]
        showRoot.playOnLoad = true
        plexBackend.load_children(targetSeason.ratingKey)
    }

    function playBestEpisodeFromList(epList) {
        if (!epList || epList.length === 0) return
        var target = null
        for (var i = 0; i < epList.length; i++) {
            if (epList[i].viewOffset > 0) { target = epList[i]; break }
        }
        if (!target) {
            for (var j = 0; j < epList.length; j++) {
                if (!epList[j].viewCount || epList[j].viewCount === 0) { target = epList[j]; break }
            }
        }
        if (!target) target = epList[0]
        showRoot.navigateTo("Item.qml", { item: target, libraryName: libraryName }, { currentIndex: pillGrid.currentIndex })
    }

    function buildMoreInfoLines() {
        var lines = []
        if (item.studio) lines.push({ label: "Network", value: item.studio })
        if (item.genres && item.genres.length > 0) lines.push({ label: "Genres", value: item.genres.join(", ") })
        if (item.actors && item.actors.length > 0) lines.push({ label: "Starring", value: item.actors.slice(0, 6).join(", ") })
        if (seasons.length > 0) lines.push({ label: "Seasons", value: seasons.length + (seasons.length === 1 ? " Season" : " Seasons") })
        return lines
    }

    function activatePill(pill, idx) {
        if (!pill) return
        var st = { currentIndex: idx }
        if (pill.id === "watch_next") {
            if (seasons.length === 0) return
            showRoot.waitingForOnDeck = true
            plexBackend.load_on_deck_for(item.ratingKey)
        } else if (pill.id === "shuffle") {
            if (seasons.length === 0) return
            showRoot.navigateTo("QueuePlay.qml", {
                shuffleScope: item.ratingKey,
                title: item.title || "",
                libraryName: libraryName
            }, st)
        } else if (pill.id === "season" && pill.season) {
            showRoot.navigateTo("ItemSeason.qml", {
                item: pill.season,
                showTitle: item.title || "",
                showArtUrl: item.artUrl || item.thumbUrl || "",
                libraryName: libraryName
            }, st)
        } else if (pill.id === "more_info") {
            moreInfoModal.metaLines = buildMoreInfoLines()
            moreInfoModal.open(0)
        } else if (pill.id === "extras") {
            showRoot.navigateTo("Extras.qml", {
                extras: extras,
                ratingKey: item.ratingKey,
                itemTitle: item.title || "",
                libraryName: libraryName
            }, st)
        } else if (pill.id === "write_nfc") {
            cardWriter.open()
        }
    }

    Connections {
        target: plexBackend

        function onChildrenLoaded(loadedItems) {
            if (showRoot.playOnLoad) {
                showRoot.playOnLoad = false
                showRoot.playBestEpisodeFromList(loadedItems)
            } else {
                showRoot.isLoading = false
                showRoot.seasons = loadedItems || []
                if (navListState.currentIndex !== undefined) {
                    pillGrid.currentIndex = Math.max(0, Math.min(navListState.currentIndex, showRoot.gridPills.length - 1))
                }
            }
        }

        function onExtrasLoaded(items) {
            showRoot.extras = items || []
        }

        function onInProgressEpisodeLoaded(episodeItem) {
            if (!showRoot.waitingForOnDeck) return
            showRoot.waitingForOnDeck = false
            if (episodeItem && episodeItem.ratingKey) {
                showRoot.navigateTo("Item.qml", { item: episodeItem, libraryName: showRoot.libraryName }, { currentIndex: pillGrid.currentIndex })
            } else {
                showRoot.startPlayFallback()
            }
        }

        function onErrorOccurred(msg) {
            showRoot.isLoading = false
            showRoot.playOnLoad = false
            showRoot.waitingForOnDeck = false
            console.log("[ItemShow] Error: " + msg)
        }
    }

    Component.onCompleted: {
        isLoading = true
        if (item.ratingKey) {
            plexBackend.load_children(item.ratingKey)
            plexBackend.load_extras(item.ratingKey)
        }
    }

    focus: true

    Keys.onPressed: function(event) {
        if (moreInfoModal.visible || cardWriter.visible) return
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    readonly property var focusedPill: pillGrid.currentItem

    ComcastShell {
        anchors.fill: parent
        sectionTitle: showRoot.libraryName
        sectionIcon: "tv"
        infoTitle: showRoot.item.title || "TV Series"
        infoSubtitle: {
            var parts = []
            if (item.contentRating) parts.push(item.contentRating)
            if (item.year) parts.push(String(item.year))
            if (seasons.length > 0) parts.push(seasons.length + (seasons.length === 1 ? " Season" : " Seasons"))
            if (item.studio) parts.push(item.studio)
            return parts.join(" \u2022 ")
        }
        infoDescription: (focusedPill && focusedPill.id === "season" && focusedPill.season && focusedPill.season.summary)
                         ? focusedPill.season.summary
                         : (item.summary || (focusedPill ? focusedPill.description : ""))
        pipImageUrl: (focusedPill && focusedPill.season && (focusedPill.season.artUrl || focusedPill.season.thumbUrl))
                     ? (focusedPill.season.artUrl || focusedPill.season.thumbUrl)
                     : (item.artUrl || item.thumbUrl || "")

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: showRoot.gridPills
            active: !moreInfoModal.visible && !cardWriter.visible
            onItemActivated: function(pill, idx) { showRoot.activatePill(pill, idx) }
        }
    }

    ComcastModal {
        id: moreInfoModal
        anchors.fill: parent
        title: showRoot.item.title || ""
        subtitle: item.year ? String(item.year) : ""
        bodyText: item.summary || "No synopsis available."
        buttons: [{ label: "Close", action: "close" }]
        onClosed: showRoot.forceActiveFocus()
    }

    NfcCardWriter {
        id: cardWriter
        anchors.fill: parent
        z: 600
        offerShuffle: true
        cardRef: item.guid || ""
        cardTitle: (item.title || "") + (item.year ? " (" + item.year + ")" : "")
        onClosed: showRoot.forceActiveFocus()
    }
}
