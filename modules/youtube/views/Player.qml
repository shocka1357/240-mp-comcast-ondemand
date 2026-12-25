import QtQuick
import "../../plex/components"

FocusScope {
    id: playerRoot

    property var navParams: ({})

    signal goBack()
    // Emitted when autoplay advances in place, so Root can move the list
    // cursor BACK returns to onto the now-playing playlist item.
    signal updateBackListState(var state)

    property var    item:     navParams.item || ({})
    property string videoUrl: item.url || ""
    property string videoId:  item.videoId || ""
    property var    playlistItems: navParams.playlistItems || []
    property int    playlistIndex: navParams.playlistIndex === undefined ? -1 : navParams.playlistIndex
    property int    backRowOffset: navParams.backRowOffset || 0

    property bool   queueMode: (navParams.queueItems || []).length > 0
    property var    queue:     []
    property int    queuePos:  0
    property int    queueBase: 0
    property bool   finalsStale: false

    property bool   overlayVisible:   false
    property bool   playbackStarted:  false
    property int    savedPositionMs:  0
    property int    choiceIndex:      0
    property string errorMessage:     ""
    property var    ytdlArgs:         []
    property int    lastStartMs:      0

    property int    lastKnownPositionMs: 0
    property int    lastKnownDurationMs: 0

    readonly property string fontBold: (typeof root !== "undefined" && root.comcastFontBold)
                                       ? root.comcastFontBold : "Liberation Sans"

    focus: true

    function buildMediaMeta(it) {
        var v = it || ({})
        return {
            title:         v.title || "YouTube",
            subtitle:      v.channelName || "",
            channel_label: "YOUTUBE",
            source_badge:  "YT",
            time_slot:     v.channelName || "",
            rating:        "",
            summary:       v.description || "",
            is_live:       false
        }
    }

    function doPlay(startMs) {
        overlayVisible = false
        lastStartMs = startMs
        var rest = []
        finalsStale = false
        if (queueMode) {
            queueBase = queuePos
            rest = queue.slice(queuePos + 1).map(function(v) { return v.url })
        }
        mpvController.loadAndPlay(videoUrl, startMs / 1000.0, 0, -2, [], [], false, -1, 0.0, "", false, "", false, [], 0.0, false, ytdlArgs, "", rest, buildMediaMeta(item))
    }

    function shuffled(list) {
        var a = list.slice()
        for (var i = a.length - 1; i > 0; i--) {
            var j = Math.floor(Math.random() * (i + 1))
            var t = a[i]; a[i] = a[j]; a[j] = t
        }
        return a
    }

    function bankProgress(it, pos, dur) {
        if (!it || !it.videoId)
            return
        if (dur > 0 && pos >= dur * 0.95)
            youtubeBackend.savePosition(it.videoId, 0, it.title || "", it.channelName || "")
        else if (pos > 5000)
            youtubeBackend.savePosition(it.videoId, pos, it.title || "", it.channelName || "")
    }

    Timer {
        id: startTimer
        interval: 50
        repeat: false
        property int pendingStartMs: 0
        onTriggered: doPlay(pendingStartMs)
    }

    function play(startMs) {
        startTimer.pendingStartMs = startMs
        startTimer.restart()
    }

    function playNextPlaylistItem() {
        if (playlistIndex < 0 || playlistIndex + 1 >= playlistItems.length)
            return false
        item = playlistItems[++playlistIndex]
        playbackStarted = false
        lastKnownPositionMs = 0
        lastKnownDurationMs = 0
        savedPositionMs = 0
        updateBackListState({ currentIndex: playlistIndex + backRowOffset })
        play(0)
        return true
    }

    Keys.onPressed: function(event) {
        if (errorMessage !== "") {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                goBack()
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                errorMessage = ""
                play(lastStartMs)
                event.accepted = true
            }
        } else if (overlayVisible) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                goBack()
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                choiceIndex = 0
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                choiceIndex = 1
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                overlayVisible = false
                play(choiceIndex === 0 ? savedPositionMs : 0)
                event.accepted = true
            }
        } else {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back) {
                mpvController.sendKey("ESC")
                event.accepted = true
            } else if (event.key === Qt.Key_Backspace) {
                mpvController.sendKey("BS")
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                mpvController.sendKey("UP")
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                mpvController.sendKey("DOWN")
                event.accepted = true
            } else if (event.key === Qt.Key_Left) {
                mpvController.sendKey("LEFT")
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                mpvController.sendKey("RIGHT")
                event.accepted = true
            } else if (event.key === Qt.Key_Space) {
                mpvController.sendKey("SPACE")
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                mpvController.sendKey("ENTER")
                event.accepted = true
            } else if (event.key === Qt.Key_I) {
                mpvController.sendKey("i")
                event.accepted = true
            } else if (event.key === Qt.Key_M) {
                mpvController.sendKey("m")
                event.accepted = true
            }
        }
    }

    Connections {
        target: mpvController

        function onPositionChanged(ms) {
            if (ms > 0) {
                playerRoot.playbackStarted = true
                playerRoot.lastKnownPositionMs = ms
            }
        }
        function onDurationChanged(ms) {
            if (ms > 0) playerRoot.lastKnownDurationMs = ms
        }

        function onPlaylistPosChanged(pos) {
            if (!playerRoot.queueMode || pos < 0)
                return
            var idx = playerRoot.queueBase + pos
            if (idx === playerRoot.queuePos || !playerRoot.queue[idx])
                return
            playerRoot.bankProgress(playerRoot.item, playerRoot.lastKnownPositionMs,
                                    playerRoot.lastKnownDurationMs)
            playerRoot.queuePos = idx
            playerRoot.item = playerRoot.queue[idx]
            mpvController.updateMediaMetadata(playerRoot.buildMediaMeta(playerRoot.item))
            playerRoot.lastKnownPositionMs = 0
            playerRoot.lastKnownDurationMs = 0
            playerRoot.finalsStale = true
        }

        function onPlaybackEnded(finalPositionMs, finalDurationMs, reason) {
            if (reason === "failed" && !playbackStarted) {
                playerRoot.errorMessage = "Playback failed. Please check your network connection and make sure yt-dlp is installed and up to date."
                return
            }
            var pos = lastKnownPositionMs || (finalsStale ? 0 : finalPositionMs)
            var dur = lastKnownDurationMs || (finalsStale ? 0 : finalDurationMs)
            bankProgress(item, pos, dur)
            var nextItemEnabled = appCore.get_setting(moduleRoot.moduleId, "autoplay_playlist_items")
            if (reason === "eof" && (nextItemEnabled === true || nextItemEnabled === "ON")
                    && playerRoot.playNextPlaylistItem())
                return
            goBack()
        }
    }

    Component.onCompleted: {
        var resolution = appCore.get_setting(moduleRoot.moduleId, "playback_resolution") || "480p"
        ytdlArgs = ["--ytdl=yes", "--ytdl-format=" + youtubeBackend.ytdlFormatForResolution(resolution)]

        if (queueMode) {
            queue    = navParams.shuffle ? shuffled(navParams.queueItems) : navParams.queueItems.slice()
            queuePos = 0
            item     = queue[0]
            play(0)
            return
        }
        if (videoUrl === "") {
            goBack()
            return
        }

        var resumeSetting = appCore.get_setting(moduleRoot.moduleId, "resume_playback") || "Ask"
        var saved = youtubeBackend.getSavedPosition(videoId)
        var savedPos = saved.pos || 0

        if (resumeSetting === "Always") {
            play(savedPos)
        } else if (savedPos > 0) {
            savedPositionMs = savedPos
            overlayVisible = true
        } else {
            play(0)
        }
    }

    // Black backing behind mpv playback + Comcast-styled loading / error state
    Rectangle {
        anchors.fill: parent
        color: "black"

        Column {
            anchors.centerIn: parent
            spacing: Math.round(root.sh * 0.025)
            visible: !overlayVisible && !playbackStarted && errorMessage === ""

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Tuning YouTube..."
                color: ComcastTheme.textYellow
                font.family: playerRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(14, Math.round(root.sh * 0.048))
            }
            Text {
                visible: (playerRoot.item.title || "") !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(root.sw * 0.72)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: playerRoot.item.title || ""
                color: ComcastTheme.textWhite
                font.family: playerRoot.fontBold
                font.bold: true
                font.pixelSize: Math.max(11, Math.round(root.sh * 0.032))
            }
        }

        Rectangle {
            visible: errorMessage !== ""
            anchors.centerIn: parent
            width: Math.round(Math.min(root.sw, root.sh * 4 / 3) * 0.76)
            height: Math.round(root.sh * 0.44)
            radius: Math.max(8, Math.round(root.sh * 0.02))
            color: ComcastTheme.bodyTop
            border.width: 2
            border.color: ComcastTheme.pillRimLight

            Column {
                anchors.centerIn: parent
                width: parent.width * 0.86
                spacing: Math.round(root.sh * 0.032)

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "YouTube Playback Error"
                    color: ComcastTheme.textYellow
                    font.family: playerRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(13, Math.round(root.sh * 0.042))
                }
                Text {
                    text: errorMessage
                    color: ComcastTheme.textWhite
                    font.family: playerRoot.fontBold
                    font.bold: true
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Math.max(11, Math.round(root.sh * 0.032))
                }
                Text {
                    text: (root.hints.select || "[ENTER]") + " Retry   " + (root.hints.back || "[ESC]") + " Back"
                    color: ComcastTheme.textMuted
                    font.family: playerRoot.fontBold
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: Math.max(10, Math.round(root.sh * 0.028))
                }
            }
        }
    }

    // Comcast-styled Resume Playback prompt
    Rectangle {
        anchors.fill: parent
        color: ComcastTheme.bodyTop
        visible: overlayVisible

        Rectangle {
            anchors.centerIn: parent
            width: Math.round(Math.min(root.sw, root.sh * 4 / 3) * 0.74)
            height: Math.round(root.sh * 0.48)
            radius: Math.max(8, Math.round(root.sh * 0.02))
            color: "#15305E"
            border.width: 2
            border.color: ComcastTheme.pillRimLight

            Column {
                anchors.centerIn: parent
                width: parent.width * 0.86
                spacing: Math.round(root.sh * 0.026)

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Resume Playback?"
                    color: ComcastTheme.textYellow
                    font.family: playerRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(14, Math.round(root.sh * 0.044))
                }

                Text {
                    visible: (playerRoot.item.title || "") !== ""
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: playerRoot.item.title || ""
                    color: ComcastTheme.textWhite
                    font.family: playerRoot.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(11, Math.round(root.sh * 0.030))
                }

                Column {
                    width: parent.width
                    spacing: Math.round(root.sh * 0.018)

                    ComcastPill {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(parent.width * 0.84)
                        height: Math.round(root.sh * 0.074)
                        text: "Resume from " + formatTime(savedPositionMs)
                        selected: choiceIndex === 0
                    }

                    ComcastPill {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(parent.width * 0.84)
                        height: Math.round(root.sh * 0.074)
                        text: "Start from Beginning"
                        selected: choiceIndex === 1
                    }
                }

                Text {
                    text: (root.hints.select || "[ENTER]") + " Select   "
                          + (root.hints.navigate || "[ARROWS]") + " Move   "
                          + (root.hints.back || "[ESC]") + " Back"
                    color: ComcastTheme.textMuted
                    font.family: playerRoot.fontBold
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: Math.max(10, Math.round(root.sh * 0.026))
                }
            }
        }
    }

    function formatTime(ms) {
        var s   = Math.floor(ms / 1000)
        var h   = Math.floor(s / 3600)
        var m   = Math.floor((s % 3600) / 60)
        var sec = s % 60
        if (h > 0)
            return h + ":" + pad(m) + ":" + pad(sec)
        return m + ":" + pad(sec)
    }

    function pad(n) { return n < 10 ? "0" + n : "" + n }
}
