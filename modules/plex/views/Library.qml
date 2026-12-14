import QtQuick
import "../components"

// Comcast On Demand Library Submenu — 2-column glossy pills for browsing a single Plex library.
FocusScope {
    id: libraryRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string libraryName: navParams.libraryName || "Library"
    property string sectionId: navParams.sectionId || ""
    property string sectionType: navParams.sectionType || "movie"

    property var menuItems: []
    property int barkerIndex: 0

    readonly property var featuredPool: (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.featuredItems)
                                        ? moduleRoot.featuredItems : []
    readonly property var currentBarker: featuredPool.length > 0
                                         ? featuredPool[barkerIndex % featuredPool.length] : null
    readonly property var focusedPill: pillGrid.currentItem

    function buildPills(caps) {
        var isTv = sectionType === "show"
        var items = []
        if (caps && caps.recommended) {
            items.push({
                label: "Recommended",
                action: "hubs",
                description: "Featured picks, recently added, and curated shelves for " + libraryName + "."
            })
        } else {
            items.push({
                label: "Recently Added",
                action: "recently_added",
                description: "Newest additions across your Plex server."
            })
        }
        items.push({
            label: "All Titles A\u2013Z",
            action: "library_all",
            description: "Browse every title in " + libraryName + " alphabetically with A\u2013Z quick jump."
        })
        items.push({
            label: "By Genre",
            action: "genre_browse",
            description: "Filter " + libraryName + " by genre such as Action, Comedy, Drama, or Sci-Fi."
        })
        items.push({
            label: "Collections",
            action: "collections",
            description: "Explore curated collections and box sets inside " + libraryName + "."
        })
        items.push({
            label: "Playlists",
            action: "playlists",
            description: "Watch or shuffle playlists associated with " + libraryName + "."
        })
        items.push({
            label: "Networks & Studios",
            action: "studios",
            description: isTv
                         ? "Browse television series grouped by broadcast or cable network."
                         : "Browse feature films grouped by studio."
        })
        items.push({
            label: "Unwatched",
            action: "unwatched",
            description: "Titles in " + libraryName + " you haven't watched yet."
        })
        items.push({
            label: "By Folder",
            action: "folders",
            description: "Walk the on-disk folder structure for " + libraryName + "."
        })
        items.push({
            label: "More Categories",
            action: "categories",
            description: "Browse additional Plex filters like Year, Decade, Content Rating, and HDR."
        })

        menuItems = items
        if (items.length > 0) {
            var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            pillGrid.currentIndex = Math.max(0, Math.min(restore, items.length - 1))
        }
    }

    function activatePill(item, idx) {
        if (!item) return
        var st = { currentIndex: idx }
        if (item.action === "genre_browse") {
            libraryRoot.navigateTo("Items.qml", {
                listType: "category_items",
                title: libraryName + " \u2022 Genres",
                sectionId: sectionId,
                categoryKey: "genre",
                libraryName: libraryName,
                sectionIcon: sectionType === "show" ? "tv" : "movies"
            }, st)
            return
        }
        libraryRoot.navigateTo("Items.qml", {
            listType: item.action,
            title: item.label,
            sectionId: sectionId,
            libraryName: libraryName,
            sectionIcon: sectionType === "show" ? "tv" : (sectionType === "clip" ? "folder" : "movies")
        }, st)
    }

    Connections {
        target: plexBackend
        function onCapabilitiesLoaded(caps) {
            libraryRoot.buildPills(caps)
        }
    }

    Timer {
        interval: 7000
        repeat: true
        running: libraryRoot.featuredPool.length > 1
        onTriggered: libraryRoot.barkerIndex = (libraryRoot.barkerIndex + 1) % libraryRoot.featuredPool.length
    }

    Component.onCompleted: {
        buildPills({ recommended: true })
        if (sectionId !== "")
            plexBackend.check_section_capabilities(sectionId)
    }

    focus: true
    Keys.onPressed: function(event) {
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    ComcastShell {
        anchors.fill: parent
        sectionTitle: libraryRoot.libraryName
        sectionIcon: libraryRoot.sectionType === "show" ? "tv" : (libraryRoot.sectionType === "clip" ? "folder" : "movies")
        infoTitle: libraryRoot.focusedPill ? libraryRoot.focusedPill.label : libraryRoot.libraryName
        infoDescription: libraryRoot.focusedPill ? libraryRoot.focusedPill.description : ""
        pipImageUrl: libraryRoot.currentBarker
                     ? (libraryRoot.currentBarker.artUrl || libraryRoot.currentBarker.thumbUrl || "") : ""
        pipCaptionTitle: libraryRoot.currentBarker ? (libraryRoot.currentBarker.title || "") : ""
        pipCaptionSubtitle: libraryRoot.currentBarker && typeof moduleRoot !== "undefined" && moduleRoot
                            ? moduleRoot.formatMetadataLine(libraryRoot.currentBarker) : ""
        pipShowCaption: true

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: libraryRoot.menuItems
            onItemActivated: function(item, idx) { libraryRoot.activatePill(item, idx) }
        }
    }
}
