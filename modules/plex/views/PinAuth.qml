import QtQuick
import "../components"

// Comcast On Demand Plex Sign-In (plex.tv/link PIN pairing) screen.
FocusScope {
    id: pinAuthRoot

    property var navParams: ({})

    signal navigateTo(string path, var params, var listState)
    signal replaceWith(string path, var params)
    signal openShellView(string path, var params)
    signal goBack()

    property string pinCode: ""
    property bool waiting: false
    property string errorMsg: ""
    property var autoUser: null

    Connections {
        target: plexBackend

        function onPinReady(code, pinId) {
            pinAuthRoot.pinCode = code
            pinAuthRoot.waiting = true
            pinAuthRoot.errorMsg = ""
        }

        function onAuthSuccess() {}

        function onUsersLoaded(users) {
            if (users.length === 1) {
                pinAuthRoot.autoUser = users[0]
                plexBackend.select_user(users[0].id)
            } else {
                pinAuthRoot.replaceWith("UserSelect.qml", { users: users })
            }
        }

        function onUserPinRequired(userId, wrongPin) {
            pinAuthRoot.waiting = false
            pinAuthRoot.replaceWith("ProfilePin.qml", {
                userId: userId,
                title: pinAuthRoot.autoUser ? pinAuthRoot.autoUser.title : "",
                reauth: false,
                wrongPin: wrongPin
            })
        }

        function onServersLoaded(servers) {
            pinAuthRoot.replaceWith("ServerSelect.qml", { servers: servers })
        }

        function onErrorOccurred(msg) {
            pinAuthRoot.waiting = false
            pinAuthRoot.errorMsg = msg
        }
    }

    Component.onCompleted: {
        plexBackend.start_pin_auth()
    }

    focus: true
    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (errorMsg !== "") {
                errorMsg = ""
                pinCode = ""
                plexBackend.start_pin_auth()
            } else {
                openShellView("modules/youtube/views/Root.qml", {})
            }
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: "Sign In to Plex"
        sectionIcon: "user"
        infoTitle: pinCode !== "" ? "Link Your Plex Account" : "Connecting to Plex..."
        infoDescription: pinCode !== ""
                         ? "On a phone or computer, visit plex.tv/link and enter the 4-character activation code below."
                         : (errorMsg !== "" ? errorMsg : "Requesting a secure device activation code from plex.tv...")
        footerHint: (errorMsg !== ""
                     ? ((root.hints.select || "[ENTER]") + " Retry   ")
                     : ((root.hints.select || "[ENTER]") + " Open YouTube   "))
                    + (root.hints.back || "[ESC]") + " Classic Menu"

        Item {
            anchors.fill: parent

            // Centered Comcast beveled activation card
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.72)
                height: Math.round(parent.height * 0.84)
                radius: Math.max(8, Math.round(height * 0.08))
                border.width: 2
                border.color: "#8EB3E2"
                color: "#153264"

                Column {
                    anchors.centerIn: parent
                    width: parent.width * 0.88
                    spacing: Math.round(parent.height * 0.055)

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "plex.tv/link"
                        color: ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(shell.bodyH * 0.082))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }

                    // Activation code pills
                    Row {
                        visible: pinAuthRoot.pinCode !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Math.round(parent.width * 0.04)

                        Repeater {
                            model: pinAuthRoot.pinCode.length
                            Rectangle {
                                width: Math.round(shell.bodyH * 0.22)
                                height: Math.round(shell.bodyH * 0.23)
                                radius: Math.max(6, Math.round(height * 0.16))
                                border.width: 2
                                border.color: ComcastTheme.pillSelRimLight
                                color: ComcastTheme.pillFillYellow

                                Text {
                                    anchors.centerIn: parent
                                    text: pinAuthRoot.pinCode.charAt(index).toUpperCase()
                                    color: ComcastTheme.textSelectedDark
                                    font.family: shell.fontBold
                                    font.bold: true
                                    font.pixelSize: Math.max(16, Math.round(parent.height * 0.62))
                                }
                            }
                        }
                    }

                    // Waiting or loading status
                    Row {
                        visible: (pinAuthRoot.waiting && pinAuthRoot.pinCode !== "") || (pinAuthRoot.pinCode === "" && pinAuthRoot.errorMsg === "")
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2

                        Text {
                            text: pinAuthRoot.pinCode !== "" ? "Waiting for authorization" : "Requesting activation code"
                            color: ComcastTheme.textWhite
                            font.family: shell.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.068))
                            style: Text.Raised
                            styleColor: ComcastTheme.textShadow
                        }
                        Text {
                            text: "..."
                            color: ComcastTheme.textYellow
                            font.family: shell.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.068))

                            SequentialAnimation on opacity {
                                running: pinAuthRoot.waiting || pinAuthRoot.pinCode === ""
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 600 }
                                NumberAnimation { to: 1.0; duration: 600 }
                            }
                        }
                    }

                    // Error readout
                    Text {
                        visible: pinAuthRoot.errorMsg !== ""
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: pinAuthRoot.errorMsg
                        color: "#FFB4AE"
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.068))
                    }

                    ComcastPill {
                        visible: pinAuthRoot.errorMsg === ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(parent.width * 0.62)
                        height: Math.round(shell.bodyH * 0.13)
                        text: "Watch YouTube"
                        selected: true
                        fontPixelSize: Math.max(10, Math.round(height * 0.48))
                    }
                }
            }
        }
    }
}
