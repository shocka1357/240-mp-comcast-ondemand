import QtQuick
import "../components"

// Comcast On Demand 4-digit Plex Home Profile PIN entry screen.
FocusScope {
    id: profilePinRoot

    property var navParams: ({})

    signal navigateTo(string path, var params, var listState)
    signal replaceWith(string path, var params)
    signal goBack()

    property string userId: navParams.userId || ""
    property string userTitle: navParams.title || ""
    property bool   reauth: navParams.reauth === true

    readonly property int slotCount: 4
    property var digits: [0, 0, 0, 0]
    property int cursor: 0

    property bool submitting: false
    property string errorMsg: navParams.wrongPin === true ? "Incorrect PIN. Please try again." : ""

    function setDigit(value) {
        var d = digits.slice()
        d[cursor] = (value + 10) % 10
        digits = d
    }

    function submit() {
        if (userId === "") return
        profilePinRoot.submitting = true
        profilePinRoot.errorMsg = ""
        var pin = digits.join("")
        if (reauth) plexBackend.reauth_select_user(userId, pin)
        else plexBackend.select_user(userId, pin)
    }

    function cancel() {
        plexBackend.cancel_pending_pin()
        goBack()
    }

    Connections {
        target: plexBackend

        function onServersLoaded(servers) {
            if (!profilePinRoot.reauth)
                profilePinRoot.replaceWith("ServerSelect.qml", { servers: servers })
        }

        function onAuthSuccess() {
            if (profilePinRoot.reauth)
                profilePinRoot.replaceWith("Libraries.qml", {})
        }

        function onUserPinRequired(uid, wrongPin) {
            profilePinRoot.submitting = false
            if (wrongPin) profilePinRoot.errorMsg = "Incorrect PIN. Please try again."
        }

        function onErrorOccurred(msg) {
            profilePinRoot.submitting = false
            profilePinRoot.errorMsg = msg
        }
    }

    focus: true
    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            cancel()
            event.accepted = true
            return
        }
        if (submitting) { event.accepted = true; return }

        if (event.key === Qt.Key_Up) {
            setDigit(digits[cursor] + 1)
        } else if (event.key === Qt.Key_Down) {
            setDigit(digits[cursor] - 1)
        } else if (event.key === Qt.Key_Left) {
            cursor = cursor > 0 ? cursor - 1 : slotCount - 1
        } else if (event.key === Qt.Key_Right) {
            cursor = cursor < slotCount - 1 ? cursor + 1 : 0
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            submit()
        } else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
            setDigit(event.key - Qt.Key_0)
            if (cursor < slotCount - 1) cursor++
        } else {
            return
        }
        event.accepted = true
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: "Profile PIN"
        sectionIcon: "user"
        infoTitle: profilePinRoot.userTitle !== "" ? ("Enter PIN for " + profilePinRoot.userTitle) : "Enter Profile PIN"
        infoDescription: profilePinRoot.submitting
                         ? "Verifying PIN with Plex..."
                         : (profilePinRoot.errorMsg !== ""
                            ? profilePinRoot.errorMsg
                            : "Use Up/Down to adjust each digit, Left/Right to move, and Select to submit.")
        footerHint: (root.hints.navigate || "[UP/DOWN]") + " Digit   "
                    + (root.hints.change || "[LEFT/RIGHT]") + " Slot   "
                    + (root.hints.select || "[ENTER]") + " Submit   "
                    + (root.hints.back || "[ESC]") + " Cancel"

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.68)
                height: Math.round(parent.height * 0.72)
                radius: Math.max(8, Math.round(height * 0.08))
                border.width: 2
                border.color: "#8EB3E2"
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1E4486" }
                    GradientStop { position: 1.0; color: "#102750" }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: Math.round(parent.height * 0.09)

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Math.round(shell.stageW * 0.032)

                        Repeater {
                            model: profilePinRoot.slotCount

                            Column {
                                spacing: Math.max(2, Math.round(shell.bodyH * 0.02))

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "\u25B2"
                                    color: profilePinRoot.cursor === index ? ComcastTheme.textYellow : "transparent"
                                    font.family: shell.fontBold
                                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.055))
                                }

                                Rectangle {
                                    width: Math.round(shell.bodyH * 0.22)
                                    height: Math.round(shell.bodyH * 0.28)
                                    radius: Math.max(6, Math.round(height * 0.14))
                                    border.width: 2
                                    border.color: profilePinRoot.cursor === index ? "#FFFFFF" : "#6D93C7"
                                    gradient: Gradient {
                                        GradientStop {
                                            position: 0.0
                                            color: profilePinRoot.cursor === index ? ComcastTheme.pillYellowTop : "#2F5BA3"
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: profilePinRoot.cursor === index ? ComcastTheme.pillYellowBot : "#19386E"
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: profilePinRoot.cursor === index
                                              ? String(profilePinRoot.digits[index]) : "\u2022"
                                        color: profilePinRoot.cursor === index
                                               ? ComcastTheme.textSelectedDark : ComcastTheme.textWhite
                                        font.family: shell.fontBold
                                        font.bold: true
                                        font.pixelSize: Math.max(16, Math.round(parent.height * 0.56))
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "\u25BC"
                                    color: profilePinRoot.cursor === index ? ComcastTheme.textYellow : "transparent"
                                    font.family: shell.fontBold
                                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.055))
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: profilePinRoot.submitting ? "Checking PIN..."
                              : (profilePinRoot.errorMsg !== "" ? profilePinRoot.errorMsg : "Press Select to unlock profile")
                        color: profilePinRoot.errorMsg !== "" ? "#FFB4AE" : ComcastTheme.textMuted
                        font.family: shell.fontBold
                        font.bold: true
                        font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.066))
                        style: Text.Raised
                        styleColor: ComcastTheme.textShadow
                    }
                }
            }
        }
    }
}
