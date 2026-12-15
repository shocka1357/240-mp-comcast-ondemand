import QtQuick
import Components
import "../components"

// Comcast On Demand Program Info / Watch screen for movies & episodes.
FocusScope {
    id: detailRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var item: navParams.item || ({})
    property string libraryName: navParams.libraryName || "On Demand"

    property var detail: null
    property var extras: []
    readonly property bool hasExtras: extras.length > 0
    property int showYear: 0

    property bool isLaunching: false
    property string pendingStartMode: "" // "resume" | "beginning" | ""
    property int audioIdx: 0
    property int subtitleIdx: 0
    property string sessionId: newSessionId()

    readonly property var activeItem: detail || item

    readonly property string displayName: {
        var base = (activeItem.type === "episode" && activeItem.grandparentTitle)
                   ? activeItem.grandparentTitle : (activeItem.title || "")
        return activeItem.editionTitle ? base + " (" + activeItem.editionTitle + ")" : base
    }

    function cardName() {
        var d = detail || item
        if (item.type === "episode") {
            var show = item.grandparentTitle || d.grandparentTitle || item.title
            if (showYear) show += " (" + showYear + ")"
            var sn = (d.parentIndex !== undefined) ? d.parentIndex : item.parentIndex
            var en = (d.index !== undefined) ? d.index : item.index
            if (sn !== undefined && en !== undefined)
                return show + " - S" + sn + "E" + en
            return show
        }
        var yr = item.year || d.year
        return yr ? displayName + " (" + yr + ")" : displayName
    }

    function showYearRequest() {
        if (item.type !== "episode" || showYear || !cardWriter.available) return
        var key = item.grandparentRatingKey || (detail ? detail.grandparentRatingKey : "")
        if (key) plexBackend.load_show_year(key)
    }

    function newSessionId() {
        var chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        var id = ""
        for (var i = 0; i < 12; i++) id += chars[Math.floor(Math.random() * chars.length)]
        return id
    }

    function formatResumeClock(ms) {
        if (!ms || ms <= 0) return "0:00"
        var s = Math.floor(ms / 1000)
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        var sec = s % 60
        if (h > 0)
            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (sec < 10 ? "0" : "") + sec
        return m + ":" + (sec < 10 ? "0" : "") + sec
    }

    function shortStreamLabel(s) {
        if (!s || !s.displayTitle) return "Default"
        var t = String(s.displayTitle)
        if (t.length > 18) return t.substring(0, 17) + "\u2026"
        return t
    }

    readonly property var actionPills: {
        var pills = []
        var d = activeItem
        var offset = d.viewOffset || 0
        if (offset > 0) {
            pills.push({
                id: "resume",
                label: "Resume (" + formatResumeClock(offset) + ")",
                description: "Continue watching from " + formatResumeClock(offset) + "."
            })
            pills.push({
                id: "beginning",
                label: "Play from Beginning",
                description: "Start playback from the beginning."
            })
        } else {
            pills.push({
                id: "watch",
                label: "Watch",
                description: "Start playing this program immediately."
            })
        }

        if (detail && detail.audioStreams && detail.audioStreams.length > 0) {
            var curAudio = detail.audioStreams[audioIdx] || detail.audioStreams[0]
            pills.push({
                id: "audio",
                label: "Audio",
                value: shortStreamLabel(curAudio),
                description: "Audio track: " + (curAudio ? curAudio.displayTitle : "Default")
                             + (detail.audioStreams.length > 1 ? " (Select to cycle tracks)." : ".")
            })
        }

        if (detail && detail.subtitleStreams && detail.subtitleStreams.length > 1) {
            var curSub = detail.subtitleStreams[subtitleIdx] || detail.subtitleStreams[0]
            pills.push({
                id: "subtitles",
                label: "Subtitles",
                value: shortStreamLabel(curSub),
                description: "Subtitles: " + (curSub ? curSub.displayTitle : "Off") + " (Select to cycle)."
            })
        }

        pills.push({
            id: "more_info",
            label: "More Info",
            description: "View full program synopsis, cast, director, studio, and technical details."
        })

        if (hasExtras) {
            pills.push({
                id: "extras",
                label: "Extras (" + extras.length + ")",
                description: "Watch trailers, behind-the-scenes featurettes, and bonus clips."
            })
        }

        if (cardWriter.available) {
            pills.push({
                id: "write_nfc",
                label: "Write NFC Card",
                description: "Program a physical NFC card to launch this title on tap."
            })
        }

        pills.push({
            id: "back",
            label: "Back",
            description: "Return to the previous On Demand menu."
        })

        return pills
    }

    function buildMoreInfoLines() {
        var d = activeItem
        var lines = []
        if (d.tagline) lines.push({ label: "Tagline", value: d.tagline })
        if (d.directors && d.directors.length > 0) lines.push({ label: "Director", value: d.directors.join(", ") })
        if (d.actors && d.actors.length > 0) lines.push({ label: "Starring", value: d.actors.slice(0, 6).join(", ") })
        if (d.genres && d.genres.length > 0) lines.push({ label: "Genres", value: d.genres.join(", ") })
        if (d.studio) lines.push({ label: "Studio", value: d.studio })
        var tech = []
        if (d.videoResolution) tech.push(String(d.videoResolution).toUpperCase())
        if (d.audioChannels > 0) tech.push(d.audioChannels + "ch Audio")
        if (d.rating > 0) tech.push("Rating " + Number(d.rating).toFixed(1) + "/10")
        if (tech.length > 0) lines.push({ label: "Details", value: tech.join(" \u2022 ") })
        return lines
    }

    function startPlayback(startMode) {
        if (!detail || isLaunching) return
        isLaunching = true
        pendingStartMode = startMode || ""

        var audioId = detail.audioStreams && detail.audioStreams[audioIdx]
            ? detail.audioStreams[audioIdx].id : ""
        var subId = detail.subtitleStreams && detail.subtitleStreams[subtitleIdx]
            ? detail.subtitleStreams[subtitleIdx].id : "0"

        if (detail.partId) {
            if (audioId) plexBackend.set_audio_stream(audioId, detail.partId)
            plexBackend.set_subtitle_stream(subId, detail.partId)
        }

        sessionId = newSessionId()

        if (detail.forceTranscode) {
            plexBackend.request_transcode(detail.ratingKey, detail.partKey, sessionId, audioId, subId, 0)
        } else {
            plexBackend.build_stream_url(detail.ratingKey, detail.partKey, sessionId)
        }
    }

    function activateAction(act) {
        if (!act || isLaunching) return
        if (act.id === "resume") {
            startPlayback("resume")
        } else if (act.id === "beginning") {
            startPlayback("beginning")
        } else if (act.id === "watch") {
            startPlayback("resume")
        } else if (act.id === "audio") {
            if (detail && detail.audioStreams && detail.audioStreams.length > 1)
                audioIdx = (audioIdx + 1) % detail.audioStreams.length
        } else if (act.id === "subtitles") {
            if (detail && detail.subtitleStreams && detail.subtitleStreams.length > 1)
                subtitleIdx = (subtitleIdx + 1) % detail.subtitleStreams.length
        } else if (act.id === "more_info") {
            moreInfoModal.metaLines = buildMoreInfoLines()
            moreInfoModal.open(0)
        } else if (act.id === "extras") {
            navigateTo("Extras.qml", {
                extras: extras,
                ratingKey: item.ratingKey,
                itemTitle: displayName,
                libraryName: libraryName
            }, { currentIndex: pillGrid.currentIndex })
        } else if (act.id === "write_nfc") {
            cardWriter.open()
        } else if (act.id === "back") {
            goBack()
        }
    }

    Connections {
        target: plexBackend

        function onShowYearReady(showRatingKey, year) {
            var key = detailRoot.item.grandparentRatingKey
                      || (detailRoot.detail ? detailRoot.detail.grandparentRatingKey : "")
            if (showRatingKey === key) detailRoot.showYear = year
        }

        function onItemLoaded(d) {
            detailRoot.detail = d
            detailRoot.showYearRequest()
            detailRoot.audioIdx = 0
            detailRoot.subtitleIdx = 0
            if (d.audioStreams) {
                for (var i = 0; i < d.audioStreams.length; i++) {
                    if (d.audioStreams[i].id === d.selectedAudioId) { detailRoot.audioIdx = i; break }
                }
            }
            if (d.subtitleStreams) {
                for (var j = 0; j < d.subtitleStreams.length; j++) {
                    if (d.subtitleStreams[j].id === d.selectedSubtitleId) { detailRoot.subtitleIdx = j; break }
                }
            }
        }

        function onStreamUrlReady(url, plexToken) {
            if (!detailRoot.detail || !detailRoot.isLaunching) return
            var d = detailRoot.detail
            var audioId = d.audioStreams && d.audioStreams[detailRoot.audioIdx]
                ? d.audioStreams[detailRoot.audioIdx].id : ""
            var subId = d.subtitleStreams && d.subtitleStreams[detailRoot.subtitleIdx]
                ? d.subtitleStreams[detailRoot.subtitleIdx].id : "0"
            var subUrl = (d.subtitleStreams && d.subtitleStreams[detailRoot.subtitleIdx])
                ? (d.subtitleStreams[detailRoot.subtitleIdx].subUrl || "") : ""

            var imageSubs = []
            if (d.subtitleStreams) {
                for (var k = 0; k < d.subtitleStreams.length; k++) {
                    if (d.subtitleStreams[k].imageSubtitle) imageSubs.push(d.subtitleStreams[k].id)
                }
            }

            var startOffset = (detailRoot.pendingStartMode === "beginning") ? 0 : (d.viewOffset || 0)
            var mode = detailRoot.pendingStartMode
            detailRoot.isLaunching = false

            detailRoot.navigateTo("Player.qml", {
                streamUrl: url,
                plexToken: plexToken,
                ratingKey: d.ratingKey,
                partKey: d.partKey,
                partId: d.partId,
                title: d.title,
                editionTitle: d.editionTitle || "",
                itemType: d.type || "",
                grandparentTitle: d.grandparentTitle || "",
                parentIndex: d.parentIndex || 0,
                episodeIndex: d.index || 0,
                year: d.year || "",
                durationDisplay: d.durationDisplay || "",
                contentRating: d.contentRating || "",
                summary: d.summary || "",
                viewOffset: startOffset,
                forceStartMode: mode,
                duration: d.duration || 0,
                audioStreams: d.audioStreams || [],
                subtitleStreams: d.subtitleStreams || [],
                selectedAudioId: audioId,
                selectedSubtitleId: subId,
                selectedSubtitleUrl: subUrl,
                sessionId: detailRoot.sessionId,
                isTranscoding: d.forceTranscode || false,
                imageSubtitleIds: imageSubs,
                markers: d.markers || []
            }, { currentIndex: pillGrid.currentIndex })
        }

        function onExtrasLoaded(items) {
            detailRoot.extras = items || []
        }

        function onErrorOccurred(msg) {
            console.log("[Item] Error: " + msg)
            detailRoot.isLaunching = false
        }
    }

    Component.onCompleted: {
        if (item.ratingKey) {
            plexBackend.load_item_detail(item.ratingKey)
            plexBackend.load_extras(item.ratingKey)
        }
        showYearRequest()
        if (navListState.currentIndex !== undefined)
            pillGrid.currentIndex = navListState.currentIndex
    }

    focus: true

    Keys.onPressed: function(event) {
        if (moreInfoModal.visible || cardWriter.visible) return
        if (isLaunching) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                isLaunching = false
                goBack()
                event.accepted = true
            }
            return
        }
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: {
            if (activeItem.type === "episode") {
                var sn = activeItem.parentIndex != null ? activeItem.parentIndex : "?"
                var en = activeItem.index != null ? activeItem.index : "?"
                return (activeItem.grandparentTitle || libraryName) + " \u2022 S" + sn + "E" + en
            }
            return libraryName || "Program Info"
        }
        sectionIcon: activeItem.type === "episode" ? "tv" : "movies"
        infoTitle: activeItem.type === "episode" ? (activeItem.title || detailRoot.displayName) : detailRoot.displayName
        infoSubtitle: (typeof moduleRoot !== "undefined" && moduleRoot)
                      ? moduleRoot.formatMetadataLine(activeItem) : ""
        infoDescription: activeItem.summary || (pillGrid.currentItem ? pillGrid.currentItem.description : "")
        pipImageUrl: activeItem.artUrl || activeItem.thumbUrl || ""
        footerRightText: detailRoot.isLaunching ? "Starting playback..." : (detail ? "" : "Loading details...")

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: detailRoot.actionPills
            active: !detailRoot.isLaunching && !moreInfoModal.visible && !cardWriter.visible
            onItemActivated: function(act) { detailRoot.activateAction(act) }
        }
    }

    // Launching overlay
    Rectangle {
        visible: detailRoot.isLaunching
        anchors.fill: parent
        color: "#CC091834"
        z: 400

        Column {
            anchors.centerIn: parent
            spacing: Math.round(detailRoot.height * 0.025)

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Tuning On Demand Stream..."
                color: ComcastTheme.textYellow
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(14, Math.round(detailRoot.height * 0.052))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: detailRoot.displayName
                color: ComcastTheme.textWhite
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(11, Math.round(detailRoot.height * 0.036))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.hints.back || "[ESC]") + " Cancel"
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.pixelSize: Math.max(10, Math.round(detailRoot.height * 0.030))
            }
        }
    }

    // More Info modal with full cast, director, genres, studio, and synopsis
    ComcastModal {
        id: moreInfoModal
        anchors.fill: parent
        title: detailRoot.displayName
        subtitle: (typeof moduleRoot !== "undefined" && moduleRoot)
                  ? moduleRoot.formatMetadataLine(activeItem) : ""
        bodyText: activeItem.summary || "No synopsis available."
        buttons: [{ label: "Close", action: "close" }]
        onClosed: detailRoot.forceActiveFocus()
    }

    NfcCardWriter {
        id: cardWriter
        anchors.fill: parent
        z: 600
        offerShuffle: false
        cardRef: (detail && detail.guid) ? detail.guid : (item.guid || "")
        cardTitle: detailRoot.cardName()
        onAvailableChanged: detailRoot.showYearRequest()
        onClosed: detailRoot.forceActiveFocus()
    }
}
