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
    property bool _selectionInitialized: false
    property bool _userMoved: false

    readonly property var featuredPool: (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.featuredItems)
                                        ? moduleRoot.featuredItems : []
    readonly property var currentBarker: featuredPool.length > 0
                                         ? featuredPool[barkerIndex % featuredPool.length] : null
    readonly property var focusedPill: pillGrid.currentItem

    function _pillsEqual(a, b) {
        if (!a || !b || a.length !== b.length) return false
        for (var i = 0; i < a.length; i++) {
            if (!a[i] || !b[i]) return false
            if (a[i].id !== b[i].id || a[i].label !== b[i].label || a[i].action !== b[i].action)
                return false
        }
        return true
    }

    function buildPills(caps) {
        var isTv = sectionType === "show"
        var items = []
        if (caps && caps.recommended) {
            items.push({
                id: "featured",
                label: "Recommended",
                action: "hubs",
                description: "Featured picks, recently added, and curated shelves for " + libraryName + "."
            })
        } else {
            items.push({
                id: "featured",
                label: "Recently Added",
                action: "recently_added",
                description: "Newest additions across your Plex server."
            })
        }
        items.push({
            id: "library_all",
            label: "All Titles A\u2013Z",
            action: "library_all",
            description: "Browse every title in " + libraryName + " alphabetically with A\u2013Z quick jump."
        })
        items.push({
            id: "genre_browse",
            label: "By Genre",
            action: "genre_browse",
            description: "Filter " + libraryName + " by genre such as Action, Comedy, Drama, or Sci-Fi."
        })
        items.push({
            id: "collections",
            label: "Collections",
            action: "collections",
            description: "Explore curated collections and box sets inside " + libraryName + "."
        })
        items.push({
            id: "playlists",
            label: "Playlists",
            action: "playlists",
            description: "Watch or shuffle playlists associated with " + libraryName + "."
        })
        items.push({
            id: "studios",
            label: "Networks & Studios",
            action: "studios",
            description: isTv
                         ? "Browse television series grouped by broadcast or cable network."
                         : "Browse feature films grouped by studio."
        })
        items.push({
            id: "unwatched",
            label: "Unwatched",
            action: "unwatched",
            description: "Titles in " + libraryName + " you haven't watched yet."
        })
        items.push({
            id: "folders",
            label: "By Folder",
            action: "folders",
            description: "Walk the on-disk folder structure for " + libraryName + "."
        })
        items.push({
            id: "categories",
            label: "More Categories",
            action: "categories",
            description: "Browse additional Plex filters like Year, Decade, Content Rating, and HDR."
        })

        if (_selectionInitialized && _pillsEqual(menuItems, items)) {
            return
        }

        var prevId = pillGrid.currentItemId
        var prevIdx = pillGrid.safeIndex
        menuItems = items

        if (items.length === 0) return

        if (!_selectionInitialized) {
            _selectionInitialized = true
            var initialId = navListState.itemId || ""
            var initialIdx = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            pillGrid.selectById(initialId, initialIdx)
        } else {
            pillGrid.selectById(prevId, prevIdx)
        }
    }

    function activatePill(item, idx) {
        if (!item) return
        var st = { currentIndex: idx, itemId: item.id || "" }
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
            onUserNavigated: libraryRoot._userMoved = true
            onItemActivated: function(item, idx) { libraryRoot.activatePill(item, idx) }
        }
    }
}
