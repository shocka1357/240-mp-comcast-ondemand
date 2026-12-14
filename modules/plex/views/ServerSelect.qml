import QtQuick
import "../components"

// Comcast On Demand Plex Server selector.
FocusScope {
    id: serverSelectRoot

    property var navParams: ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var servers: navParams.servers || []
    property bool switching: navParams.switching === true
    property string activeServerName: ""

    readonly property var serverPills: {
        var list = []
        for (var i = 0; i < servers.length; i++) {
            var s = servers[i]
            var isCurrent = (s.name === activeServerName)
            list.push({
                label: s.name || "Plex Server",
                value: isCurrent ? "ACTIVE" : (s.local ? "LAN" : (s.relay ? "RELAY" : "")),
                server: s,
                description: isCurrent
                             ? ("Currently connected to " + (s.name || "this Plex Media Server") + ".")
                             : ("Switch your On Demand catalog to " + (s.name || "this Plex Media Server") + ".")
            })
        }
        return list
    }

    Connections {
        target: plexBackend

        function onServersLoaded(loadedServers) {
            serverSelectRoot.servers = loadedServers || []
        }

        function onAuthSuccess() {
            if (serverSelectRoot.switching) {
                serverSelectRoot.goBack()
            } else {
                serverSelectRoot.navigateTo("Libraries.qml", {}, {})
            }
        }

        function onErrorOccurred(msg) {
            console.log("[ServerSelect] Error: " + msg)
        }
    }

    Component.onCompleted: {
        activeServerName = plexBackend.get_active_server_name()
        for (var i = 0; i < servers.length; i++) {
            if (servers[i].name === activeServerName) {
                pillGrid.currentIndex = i
                break
            }
        }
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
        sectionTitle: "Select Server"
        sectionIcon: "settings"
        infoTitle: focusedPill ? focusedPill.label : "Plex Media Servers"
        infoDescription: focusedPill ? focusedPill.description : "Choose a Plex Media Server to browse On Demand."
        footerRightText: servers.length + (servers.length === 1 ? " Server" : " Servers")

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: serverSelectRoot.serverPills
            onItemActivated: function(item) {
                if (item && item.server) plexBackend.select_server(item.server.machineId)
            }
        }
    }
}
