import QtQuick
import "../components"

// Comcast On Demand Saved Searches screen — launch or manage saved Plex queries.
FocusScope {
    id: savedRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var savedList: []
    property bool deleteMode: false

    readonly property var gridPills: {
        var pills = []
        pills.push({
            id: "new_search",
            label: "New Search",
            description: "Open the Find Shows keypad to search movies, TV shows, and episodes."
        })
        if (savedList.length > 0) {
            pills.push({
                id: "toggle_delete",
                label: deleteMode ? "Done Managing" : "Delete Saved Search",
                value: deleteMode ? "DELETE ON" : "",
                description: deleteMode
                             ? "Delete mode active: select any saved query below to remove it."
                             : "Switch to delete mode to remove old saved searches."
            })
        }
        for (var i = 0; i < savedList.length; i++) {
            var q = savedList[i]
            pills.push({
                id: "saved_query",
                label: q,
                query: q,
                value: deleteMode ? "DELETE" : "",
                description: deleteMode
                             ? ("Select to remove \"" + q + "\" from Saved Searches.")
                             : ("Run saved Plex search for \"" + q + "\".")
            })
        }
        return pills
    }

    function reloadSaved() {
        savedList = plexBackend.get_saved_searches() || []
        if (savedList.length === 0) deleteMode = false
        if (pillGrid.currentIndex >= gridPills.length)
            pillGrid.currentIndex = Math.max(0, gridPills.length - 1)
    }

    function activatePill(item, idx) {
        if (!item) return
        if (item.id === "new_search") {
            savedRoot.navigateTo("Search.qml", {}, { currentIndex: idx })
        } else if (item.id === "toggle_delete") {
            deleteMode = !deleteMode
        } else if (item.id === "saved_query") {
            if (deleteMode) {
                plexBackend.delete_search(item.query)
                reloadSaved()
            } else {
                savedRoot.navigateTo("Search.qml", { initialQuery: item.query }, { currentIndex: idx })
            }
        }
    }

    Connections {
        target: plexBackend
        function onSavedSearchesChanged() { savedRoot.reloadSaved() }
    }

    Component.onCompleted: {
        reloadSaved()
        if (navListState.currentIndex !== undefined)
            pillGrid.currentIndex = Math.max(0, Math.min(navListState.currentIndex, gridPills.length - 1))
    }

    focus: true
    Keys.onPressed: function(event) {
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            if (deleteMode) deleteMode = false
            else goBack()
            event.accepted = true
        }
    }

    readonly property var focusedPill: pillGrid.currentItem

    ComcastShell {
        anchors.fill: parent
        sectionTitle: "Saved Searches"
        sectionIcon: "search"
        infoTitle: focusedPill ? focusedPill.label : "Saved Searches"
        infoDescription: focusedPill ? focusedPill.description
                         : "Save frequent searches from Find Shows for one-click access."
        footerRightText: savedList.length > 0 ? (savedList.length + " Saved") : "No saved searches yet"

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: savedRoot.gridPills
            onItemActivated: function(item, idx) { savedRoot.activatePill(item, idx) }
        }
    }
}
