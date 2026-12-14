import QtQuick
import Components
import "../components"

// Comcast On Demand Season Episode list — live episode still in PiP, episode air date,
// duration, and synopsis in steel-blue info banner.
FocusScope {
    id: seasonRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var item: navParams.item || ({})
    property string showTitle: navParams.showTitle || item.grandparentTitle || ""
    property string showArtUrl: navParams.showArtUrl || ""
    property string libraryName: navParams.libraryName || "TV Shows"

    property var episodes: []
    property var extras: []
    property bool isLoading: false

    readonly property bool hasExtras: extras.length > 0
    readonly property bool resumeAvailable: {
        for (var i = 0; i < episodes.length; i++) {
            if (episodes[i].viewOffset > 0) return true
        }
        return false
    }

    // Focus zone: "actions" (Watch Next / Shuffle / Extras / NFC) | "list" (episodes)
    property string focusZone: "list"
    property int actionIndex: 0

    readonly property var topActions: {
        var acts = [
            { id: "watch_next", label: resumeAvailable ? "Resume" : "Watch" },
            { id: "shuffle", label: "Shuffle" }
        ]
        if (hasExtras) acts.push({ id: "extras", label: "Extras" })
        if (cardWriter.available) acts.push({ id: "write_nfc", label: "NFC Card" })
        return acts
    }

    readonly property var focusedEp: (episodeList.currentIndex >= 0 && episodeList.currentIndex < episodes.length)
                                     ? episodes[episodeList.currentIndex] : null

    function seasonLabel() {
        if (item.index === 0) return "Specials"
        if (item.index) return "Season " + item.index
        return item.title || "Episodes"
    }

    function playBestEpisode() {
        if (episodes.length === 0) return
        var target = null
        for (var i = 0; i < episodes.length; i++) {
            if (episodes[i].viewOffset > 0) { target = episodes[i]; break }
        }
        if (!target) {
            for (var j = 0; j < episodes.length; j++) {
                if (!episodes[j].viewCount || episodes[j].viewCount === 0) { target = episodes[j]; break }
            }
        }
        if (!target) target = episodes[0]
        var ep = Object.assign({}, target)
        if (!ep.viewOffset) ep.viewOffset = 0
        seasonRoot.navigateTo("Item.qml", {
            item: ep,
            libraryName: libraryName
        }, { currentIndex: episodeList.currentIndex })
    }

    function activateTopAction(act) {
        if (!act) return
        if (act.id === "watch_next") {
            playBestEpisode()
        } else if (act.id === "shuffle") {
            var lbl = seasonLabel()
            seasonRoot.navigateTo("QueuePlay.qml", {
                shuffleScope: item.ratingKey,
                title: showTitle + (lbl ? " - " + lbl : ""),
                libraryName: libraryName
            }, { currentIndex: episodeList.currentIndex })
        } else if (act.id === "extras") {
            var lbl2 = seasonLabel()
            seasonRoot.navigateTo("Extras.qml", {
                extras: extras,
                ratingKey: item.ratingKey,
                itemTitle: showTitle + (lbl2 ? " - " + lbl2 : ""),
                libraryName: libraryName
            }, { currentIndex: episodeList.currentIndex })
        } else if (act.id === "write_nfc") {
            cardWriter.open()
        }
    }

    function epMeta(ep) {
        if (!ep) return ""
        var parts = []
        if (ep.originallyAvailableAt) parts.push("Aired " + ep.originallyAvailableAt)
        else if (ep.year) parts.push(String(ep.year))
        if (ep.durationDisplay) parts.push(ep.durationDisplay)
        if (ep.contentRating) parts.push(ep.contentRating)
        var res = (typeof moduleRoot !== "undefined" && moduleRoot) ? moduleRoot.formatResolutionBadge(ep.videoResolution) : ""
        if (res !== "") parts.push(res)
        return parts.join(" \u2022 ")
    }

    Connections {
        target: plexBackend

        function onChildrenLoaded(loadedItems) {
            seasonRoot.isLoading = false
            seasonRoot.episodes = loadedItems || []
            if (seasonRoot.episodes.length > 0) {
                var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
                episodeList.currentIndex = Math.max(0, Math.min(restore, seasonRoot.episodes.length - 1))
                episodeList.positionViewAtIndex(episodeList.currentIndex, ListView.Contain)
            }
        }

        function onExtrasLoaded(items) {
            seasonRoot.extras = items || []
        }

        function onErrorOccurred(msg) {
            seasonRoot.isLoading = false
            console.log("[ItemSeason] Error: " + msg)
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
        if (cardWriter.visible) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
            return
        }

        if (focusZone === "actions") {
            if (event.key === Qt.Key_Left) {
                actionIndex = (actionIndex - 1 + topActions.length) % topActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                actionIndex = (actionIndex + 1) % topActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                if (episodes.length > 0) focusZone = "list"
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                activateTopAction(topActions[actionIndex])
                event.accepted = true
            }
            return
        }

        if (event.key === Qt.Key_Up) {
            if (episodeList.currentIndex > 0) {
                episodeList.currentIndex--
                episodeList.positionViewAtIndex(episodeList.currentIndex, ListView.Contain)
            } else {
                focusZone = "actions"
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (episodeList.currentIndex < episodes.length - 1) {
                episodeList.currentIndex++
                episodeList.positionViewAtIndex(episodeList.currentIndex, ListView.Contain)
            } else {
                focusZone = "actions"
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (focusedEp) {
                seasonRoot.navigateTo("Item.qml", {
                    item: focusedEp,
                    libraryName: libraryName
                }, { currentIndex: episodeList.currentIndex })
            }
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: seasonRoot.showTitle + " \u2022 " + seasonRoot.seasonLabel()
        sectionIcon: "tv"
        infoTitle: focusZone === "actions" && topActions[actionIndex]
                   ? topActions[actionIndex].label
                   : (focusedEp ? ("E" + (focusedEp.index || (episodeList.currentIndex + 1)) + " \u2014 " + (focusedEp.title || "")) : seasonRoot.seasonLabel())
        infoSubtitle: focusZone === "list" ? seasonRoot.epMeta(focusedEp) : (episodes.length + " Episodes")
        infoDescription: focusZone === "list" && focusedEp && focusedEp.summary
                         ? focusedEp.summary
                         : (item.summary || "Select an episode to view details or start playback.")
        pipImageUrl: (focusedEp && (focusedEp.thumbUrl || focusedEp.artUrl))
                     ? (focusedEp.thumbUrl || focusedEp.artUrl)
                     : (item.thumbUrl || item.artUrl || seasonRoot.showArtUrl)
        footerRightText: episodes.length > 0
                         ? ("Episode " + (episodeList.currentIndex + 1) + " of " + episodes.length) : ""

        Item {
            anchors.fill: parent

            // Top quick action pills (Resume/Watch Next, Shuffle Season, Extras, Write NFC)
            Row {
                id: topBar
                x: shell.contentMarginX
                y: Math.round(parent.height * 0.036)
                spacing: Math.round(parent.width * 0.015)
                height: Math.round(parent.height * 0.135)

                Repeater {
                    model: seasonRoot.topActions
                    ComcastPill {
                        width: Math.round((shell.stageW - shell.contentMarginX * 2 - topBar.spacing * (seasonRoot.topActions.length - 1)) / seasonRoot.topActions.length)
                        height: topBar.height
                        text: modelData.label
                        selected: seasonRoot.focusZone === "actions" && seasonRoot.actionIndex === index
                        fontPixelSize: Math.max(9, Math.round(height * 0.44))
                    }
                }
            }

            Text {
                visible: seasonRoot.isLoading || seasonRoot.episodes.length === 0
                anchors.centerIn: parent
                text: seasonRoot.isLoading ? "Loading episodes..." : "No episodes found."
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.080))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            Rectangle {
                visible: !seasonRoot.isLoading && seasonRoot.episodes.length > 0
                x: shell.contentMarginX
                y: topBar.y + topBar.height + Math.round(parent.height * 0.025)
                width: parent.width - shell.contentMarginX * 2
                height: parent.height - y - Math.round(parent.height * 0.105)
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: "#0F2652"
                border.width: 1
                border.color: "#436AA5"
                clip: true

                ListView {
                    id: episodeList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: seasonRoot.episodes
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / 5))

                    delegate: ComcastListRow {
                        width: episodeList.width
                        height: episodeList.rowH
                        rowIndex: index
                        prefixText: "E" + (modelData.index || (index + 1))
                        title: modelData.title || ""
                        rightText: modelData.durationDisplay || ""
                        badgeText: (typeof moduleRoot !== "undefined" && moduleRoot)
                                   ? moduleRoot.formatResolutionBadge(modelData.videoResolution) : ""
                        progressRatio: (modelData.viewOffset > 0 && modelData.duration > 0)
                                       ? (modelData.viewOffset / modelData.duration) : 0.0
                        watched: (typeof moduleRoot !== "undefined" && moduleRoot) ? moduleRoot.isWatched(modelData) : false
                        showWatched: (typeof moduleRoot !== "undefined" && moduleRoot) ? moduleRoot.showWatchedIndicators : false
                        selected: seasonRoot.focusZone === "list" && episodeList.currentIndex === index
                    }
                }
            }

            // More Choices indicator when season has >5 episodes
            Row {
                visible: !seasonRoot.isLoading && seasonRoot.episodes.length > 5
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.022)
                spacing: Math.round(parent.width * 0.012)

                Text {
                    visible: !episodeList.atYBeginning
                    text: "\u25B2"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.062))
                }
                Text {
                    text: "More"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.070))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    visible: !episodeList.atYEnd
                    text: "\u25BC"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.062))
                }
                Text {
                    text: "Choices"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.070))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
            }
        }
    }

    NfcCardWriter {
        id: cardWriter
        anchors.fill: parent
        z: 600
        offerShuffle: true
        cardRef: item.guid || ""
        cardTitle: seasonRoot.showTitle
                   + (item.parentYear ? " (" + item.parentYear + ")" : "")
                   + (item.index !== undefined ? " - S" + item.index : "")
        onClosed: seasonRoot.forceActiveFocus()
    }
}
