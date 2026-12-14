import QtQuick
import "../components"

// Comcast TV Guide live channel lineup — switches the header red badge to "TV GUIDE"
// and tunes selected Plex DVR channels via LivePlayer.qml.
FocusScope {
    id: channelsRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string libraryName: navParams.libraryName || "TV Guide"
    property var channels: []
    property bool loaded: false
    property string errorMessage: ""

    readonly property var focusedChannel: (channelList.currentIndex >= 0 && channelList.currentIndex < channels.length)
                                          ? channels[channelList.currentIndex] : null

    Connections {
        target: plexBackend

        function onLiveChannelsLoaded(items) {
            channelsRoot.channels = items || []
            channelsRoot.loaded = true
            if (channelsRoot.channels.length > 0) {
                var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
                channelList.currentIndex = Math.max(0, Math.min(restore, channelsRoot.channels.length - 1))
                channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain)
            }
        }

        function onErrorOccurred(msg) {
            console.log("[LiveChannels] Error: " + msg)
            channelsRoot.loaded = true
            channelsRoot.errorMessage = msg
        }
    }

    Component.onCompleted: plexBackend.load_live_channels()

    focus: true

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
            return
        }
        if (channels.length === 0) return
        if (event.key === Qt.Key_Up) {
            channelList.currentIndex = channelList.currentIndex > 0 ? channelList.currentIndex - 1 : channels.length - 1
            channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            channelList.currentIndex = channelList.currentIndex < channels.length - 1 ? channelList.currentIndex + 1 : 0
            channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_PageDown) {
            channelList.currentIndex = Math.min(channels.length - 1, channelList.currentIndex + 6)
            channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_PageUp) {
            channelList.currentIndex = Math.max(0, channelList.currentIndex - 6)
            channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            channelsRoot.navigateTo("LivePlayer.qml", {
                channel: channels[channelList.currentIndex]
            }, { currentIndex: channelList.currentIndex })
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        badgeMode: "tv_guide"
        sectionTitle: "TV Guide"
        sectionIcon: "guide"
        infoTitle: focusedChannel
                   ? ((focusedChannel.number ? ("Ch " + focusedChannel.number + " \u2022 ") : "") + (focusedChannel.title || "Channel"))
                   : "Live TV Lineup"
        infoSubtitle: focusedChannel && focusedChannel.callSign ? ("Station: " + focusedChannel.callSign + " \u2022 Live DVR") : "Plex Live TV & DVR"
        infoDescription: errorMessage !== "" ? errorMessage
                         : (focusedChannel ? "Press Select to tune this live channel."
                            : (loaded ? "No live DVR channels were found on this Plex server." : "Loading live channel lineup..."))
        pipImageUrl: focusedChannel ? (focusedChannel.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Tune Channel   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: channels.length > 0
                         ? ("Channel " + (channelList.currentIndex + 1) + " of " + channels.length) : ""

        Item {
            anchors.fill: parent

            Text {
                visible: channelsRoot.channels.length === 0
                anchors.centerIn: parent
                width: parent.width * 0.78
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: channelsRoot.errorMessage !== "" ? channelsRoot.errorMessage
                      : (channelsRoot.loaded ? "No tunable channels available." : "Loading TV Guide channels...")
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.080))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            Rectangle {
                visible: channelsRoot.channels.length > 0
                x: shell.contentMarginX
                y: Math.round(parent.height * 0.04)
                width: parent.width - shell.contentMarginX * 2
                height: parent.height - y - Math.round(parent.height * 0.11)
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: "#0F2652"
                border.width: 1
                border.color: "#436AA5"
                clip: true

                ListView {
                    id: channelList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: channelsRoot.channels
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / 6))

                    delegate: ComcastListRow {
                        width: channelList.width
                        height: channelList.rowH
                        rowIndex: index
                        prefixText: modelData.number || ""
                        title: modelData.title || ""
                        rightText: modelData.callSign || "LIVE"
                        badgeText: "LIVE"
                        selected: channelList.currentIndex === index
                    }
                }
            }

            Row {
                visible: channelsRoot.channels.length > 6
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.024)
                spacing: Math.round(parent.width * 0.012)

                Text {
                    visible: !channelList.atYBeginning
                    text: "\u25B2"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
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
                    visible: !channelList.atYEnd
                    text: "\u25BC"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
                }
                Text {
                    text: "Channels"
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
