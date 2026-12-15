import QtQuick
import "../components"

// Comcast On Demand Bonus Features & Extras list.
FocusScope {
    id: extrasRoot

    property var navParams: ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var extras: navParams.extras || []
    property string itemTitle: navParams.itemTitle || "Extras"
    property string libraryName: navParams.libraryName || "Extras"
    property var launchingExtra: null
    property string sessionId: ""

    readonly property var focusedExtra: (itemList.currentIndex >= 0 && itemList.currentIndex < extras.length)
                                        ? extras[itemList.currentIndex] : null

    function newSessionId() {
        var chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        var id = ""
        for (var i = 0; i < 12; i++) id += chars[Math.floor(Math.random() * chars.length)]
        return id
    }

    Connections {
        target: plexBackend

        function onExtrasLoaded(items) {
            if (!items || items.length === 0) return
            var idx = itemList.currentIndex
            extrasRoot.extras = items
            itemList.currentIndex = Math.min(Math.max(idx, 0), items.length - 1)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
        }

        function onStreamUrlReady(url, plexToken) {
            var d = extrasRoot.launchingExtra
            if (!d) return

            var subId = "0", subUrl = ""
            if (d.subtitleStreams) {
                for (var k = 0; k < d.subtitleStreams.length; k++) {
                    if (d.subtitleStreams[k].id === d.selectedSubtitleId) {
                        subId = d.subtitleStreams[k].id
                        subUrl = d.subtitleStreams[k].subUrl || ""
                        break
                    }
                }
            }
            var imageSubs = []
            if (d.subtitleStreams) {
                for (var m = 0; m < d.subtitleStreams.length; m++) {
                    if (d.subtitleStreams[m].imageSubtitle) imageSubs.push(d.subtitleStreams[m].id)
                }
            }

            extrasRoot.launchingExtra = null
            extrasRoot.navigateTo("Player.qml", {
                streamUrl: url,
                plexToken: plexToken,
                ratingKey: d.ratingKey,
                partKey: d.partKey,
                partId: d.partId,
                title: d.title,
                editionTitle: d.editionTitle || "",
                itemType: d.type || "clip",
                grandparentTitle: extrasRoot.itemTitle || "",
                year: d.year || "",
                durationDisplay: d.durationDisplay || "",
                contentRating: d.contentRating || "",
                summary: d.summary || "",
                viewOffset: d.viewOffset || 0,
                duration: d.duration || 0,
                audioStreams: d.audioStreams || [],
                subtitleStreams: d.subtitleStreams || [],
                selectedAudioId: d.selectedAudioId || "",
                selectedSubtitleId: subId,
                selectedSubtitleUrl: subUrl,
                sessionId: extrasRoot.sessionId,
                isTranscoding: d.forceTranscode || false,
                imageSubtitleIds: imageSubs,
                allowAutoplay: false
            }, { currentIndex: itemList.currentIndex })
        }

        function onErrorOccurred(msg) {
            console.log("[Extras] Error: " + msg)
            extrasRoot.launchingExtra = null
        }
    }

    Component.onCompleted: {
        if (extras.length > 0) {
            var st = navParams.navListState || ({})
            var restore = (st.currentIndex !== undefined) ? st.currentIndex : 0
            itemList.currentIndex = Math.min(restore, extras.length - 1)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
        }
        if (navParams.ratingKey) plexBackend.load_extras(navParams.ratingKey)
    }

    focus: true

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            launchingExtra = null
            goBack()
            event.accepted = true
            return
        }
        if (launchingExtra || extras.length === 0) return
        if (event.key === Qt.Key_Up) {
            itemList.currentIndex = itemList.currentIndex > 0 ? itemList.currentIndex - 1 : extras.length - 1
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            itemList.currentIndex = itemList.currentIndex < extras.length - 1 ? itemList.currentIndex + 1 : 0
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var d = extras[itemList.currentIndex]
            if (!d) return
            launchingExtra = d
            sessionId = newSessionId()
            if (d.forceTranscode) {
                plexBackend.request_transcode(d.ratingKey, d.partKey, sessionId,
                                              d.selectedAudioId || "",
                                              d.selectedSubtitleId || "0", 0)
            } else {
                plexBackend.build_stream_url(d.ratingKey, d.partKey, sessionId)
            }
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: extrasRoot.itemTitle + " \u2022 Extras"
        sectionIcon: "star"
        infoTitle: focusedExtra ? (focusedExtra.title || "Extra") : "Extras"
        infoSubtitle: focusedExtra ? ((focusedExtra.extraTypeLabel || "Extra")
                                      + (focusedExtra.durationDisplay ? (" \u2022 " + focusedExtra.durationDisplay) : "")) : ""
        infoDescription: focusedExtra && focusedExtra.summary ? focusedExtra.summary : "Select a bonus feature or trailer to play."
        pipImageUrl: focusedExtra ? (focusedExtra.thumbUrl || focusedExtra.artUrl || "") : ""
        footerRightText: extras.length > 0 ? ("Extra " + (itemList.currentIndex + 1) + " of " + extras.length) : ""

        Rectangle {
            x: shell.contentMarginX
            y: Math.round(parent.height * 0.04)
            width: parent.width - shell.contentMarginX * 2
            height: parent.height - y - Math.round(parent.height * 0.06)
            radius: Math.max(3, Math.round(shell.stageH * 0.008))
            color: "#0F2652"
            border.width: 1
            border.color: "#436AA5"
            clip: true

            ListView {
                id: itemList
                anchors.fill: parent
                anchors.margins: 2
                model: extrasRoot.extras
                clip: true

                readonly property real rowH: Math.max(24, Math.floor(height / 6))

                delegate: ComcastListRow {
                    width: itemList.width
                    height: itemList.rowH
                    rowIndex: index
                    prefixText: modelData.extraTypeLabel || "Extra"
                    title: modelData.title || ""
                    rightText: modelData.durationDisplay || ""
                    selected: itemList.currentIndex === index
                }
            }
        }
    }
}
