import QtQuick
import "../components"

// Comcast On Demand Plex Home User Profile selector.
FocusScope {
    id: userSelectRoot

    property var navParams: ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var users: navParams.users || []
    property string errorMsg: ""

    readonly property var userPills: {
        var list = []
        for (var i = 0; i < users.length; i++) {
            var u = users[i]
            var badge = u.protected ? "PIN" : (u.admin ? "Admin" : (u.managed ? "Managed" : ""))
            list.push({
                label: u.title || "User",
                value: badge,
                user: u,
                description: u.protected
                             ? ("PIN-protected profile. Select to enter PIN and sign in as " + (u.title || "this user") + ".")
                             : ("Sign in to Plex On Demand as " + (u.title || "this user") + ".")
            })
        }
        return list
    }

    function titleFor(userId) {
        for (var i = 0; i < users.length; i++)
            if (users[i].id === userId) return users[i].title || ""
        return ""
    }

    Connections {
        target: plexBackend

        function onUsersLoaded(loadedUsers) {
            userSelectRoot.users = loadedUsers || []
            if (userSelectRoot.users.length > 0 && pillGrid.currentIndex >= userSelectRoot.users.length)
                pillGrid.currentIndex = 0
        }

        function onUserPinRequired(userId, wrongPin) {
            userSelectRoot.navigateTo("ProfilePin.qml", {
                userId: userId,
                title: userSelectRoot.titleFor(userId),
                reauth: userSelectRoot.navParams.reauth === true,
                wrongPin: wrongPin
            }, {})
        }

        function onServersLoaded(servers) {
            if (!navParams.reauth) {
                userSelectRoot.navigateTo("ServerSelect.qml", { servers: servers }, {})
            }
        }

        function onAuthSuccess() {
            if (navParams.reauth) {
                userSelectRoot.navigateTo("Libraries.qml", {}, {})
            }
        }

        function onErrorOccurred(msg) {
            console.log("[UserSelect] Error: " + msg)
            userSelectRoot.errorMsg = msg
        }
    }

    Component.onCompleted: {
        if (!navParams.users || navParams.users.length === 0)
            plexBackend.load_users_from_cache()
    }

    focus: true
    Keys.onPressed: function(event) {
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    readonly property var focusedPill: pillGrid.currentItem

    ComcastShell {
        anchors.fill: parent
        sectionTitle: "Select Profile"
        sectionIcon: "user"
        infoTitle: errorMsg !== "" ? "Profile Sign-In Error"
                   : (focusedPill ? focusedPill.label : "Who's Watching?")
        infoDescription: errorMsg !== "" ? errorMsg
                         : (focusedPill ? focusedPill.description : "Choose a Plex Home profile to browse On Demand.")
        footerRightText: users.length + (users.length === 1 ? " Profile" : " Profiles")

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: userSelectRoot.userPills
            onItemActivated: function(item) {
                if (!item || !item.user) return
                userSelectRoot.errorMsg = ""
                if (navParams.reauth) plexBackend.reauth_select_user(item.user.id)
                else plexBackend.select_user(item.user.id)
            }
        }
    }
}
