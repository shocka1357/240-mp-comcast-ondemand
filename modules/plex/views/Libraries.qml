import QtQuick
import "../components"

// Comcast On Demand Root Hub — 2-column x 5-row glossy pill menu mirroring the
// classic Comcast i-Guide layout with 100% live Plex destinations.
FocusScope {
    id: hubRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal replaceWith(string path, var params)
    signal openShellView(string path, var params)
    signal goBack()

    property var rawLibraries: []
    property bool librariesLoadedFlag: false
    property string serverName: ""
    property string userName: ""
    property var switchableServers: []
    property string errorMsg: ""

    property var menuPills: []
    property int barkerIndex: 0
    property bool autostartSession: false

    readonly property var featuredPool: (typeof moduleRoot !== "undefined" && moduleRoot && moduleRoot.featuredItems)
                                        ? moduleRoot.featuredItems : []
    readonly property var currentBarker: featuredPool.length > 0
                                         ? featuredPool[barkerIndex % featuredPool.length] : null
    readonly property var focusedPill: pillGrid.currentItem
    readonly property int currentPillIndex: pillGrid.currentIndex

    function buildHubPills(libs) {
        var movieLib = null
        var tvLib = null
        var hasLiveTv = false
        var hasContinue = false
        var extraLibs = []

        for (var i = 0; i < libs.length; i++) {
            var lib = libs[i]
            if (!lib) continue
            if (lib.key === "continue_watching") {
                hasContinue = true
            } else if (lib.key === "live_tv") {
                hasLiveTv = true
            } else if (lib.sectionType === "movie" && !movieLib) {
                movieLib = lib
            } else if (lib.sectionType === "show" && !tvLib) {
                tvLib = lib
            } else {
                extraLibs.push(lib)
            }
        }

        // Page 1: 10 authentic Comcast On Demand slots mapped to live Plex destinations
        var pills = []
        pills.push({
            id: "search",
            label: "Search TV & On Demand",
            description: "Search all TV shows, movies, and On Demand titles across your Plex library."
        })
        pills.push({
            id: "continue_watching",
            label: "Continue Watching",
            description: hasContinue
                         ? "Resume movies and episodes currently in progress on your Plex profile."
                         : "View and resume recently watched movies and episodes."
        })
        pills.push({
            id: "movies",
            label: movieLib ? movieLib.title : "Movies",
            library: movieLib,
            description: "Browse feature films by genre, collection, studio, or full A\u2013Z catalog."
        })
        pills.push({
            id: "tv_shows",
            label: tvLib ? tvLib.title : "TV Shows",
            library: tvLib,
            description: "Browse television series, seasons, episodes, and unwatched shows."
        })
        pills.push({
            id: "hd",
            label: "HD",
            description: "Watch high-definition 720p, 1080p, and 4K titles available On Demand."
        })
        pills.push({
            id: "kids",
            label: "Kids",
            description: "Family-friendly movies, animation, and kids shows rated for all ages."
        })
        pills.push({
            id: "collections",
            label: "Collections",
            description: "Explore curated movie franchises, box sets, and Plex collections."
        })
        pills.push({
            id: "youtube",
            label: "YouTube",
            description: "Watch YouTube subscriptions, channels, playlists, Watch Later, and history."
        })

        var usedRecentlyAddedSlot9 = false
        if (hasLiveTv) {
            pills.push({
                id: "live_tv",
                label: "Live TV",
                description: "Tune live channels from your Plex DVR in the classic TV Guide."
            })
        } else {
            usedRecentlyAddedSlot9 = true
            pills.push({
                id: "recently_added",
                label: "Recently Added",
                description: "Discover the newest movies and TV episodes added to your Plex server."
            })
        }

        pills.push({
            id: "saved_searches",
            label: "Saved Searches",
            description: "Quickly rerun your saved Plex search queries anytime."
        })

        // Page 2 ("More ▼ Choices"): Additional Plex libraries + browse hubs + system options
        if (!usedRecentlyAddedSlot9) {
            pills.push({
                id: "recently_added",
                label: "Recently Added",
                description: "Discover the newest movies and TV episodes added to your Plex server."
            })
        }
        for (var e = 0; e < extraLibs.length; e++) {
            pills.push({
                id: "extra_lib",
                label: extraLibs[e].title,
                library: extraLibs[e],
                description: "Browse titles, collections, and folders in " + extraLibs[e].title + "."
            })
        }
        pills.push({
            id: "genres",
            label: "Genres",
            description: "Explore movies and TV series organized by genre across all libraries."
        })
        pills.push({
            id: "playlists",
            label: "Playlists",
            description: "Play or shuffle your custom Plex video playlists."
        })
        pills.push({
            id: "studios",
            label: "Networks & Studios",
            description: "Browse programs grouped by television network and film studio."
        })
        pills.push({
            id: "switch_profile",
            label: "Switch Profile",
            description: "Change the active Plex Home user profile (" + (userName || "Account") + ")."
        })
        if (switchableServers.length > 1) {
            pills.push({
                id: "switch_server",
                label: "Switch Server",
                description: "Connect to another Plex Media Server (" + (serverName || "Server") + ")."
            })
        }
        pills.push({
            id: "settings",
            label: "Settings",
            description: "Configure On Demand branding, display framing, playback quality, and controls."
        })
        pills.push({
            id: "classic_quit",
            label: "Classic Menu / Quit",
            description: "Open the classic 240-MP module list, system settings, or exit the player."
        })

        menuPills = pills
        if (pills.length > 0) {
            var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            pillGrid.currentIndex = Math.max(0, Math.min(restore, pills.length - 1))
        }
    }

    function activatePill(item, idx) {
        if (!item) return
        var state = { currentIndex: idx }
        if (item.id === "search") {
            hubRoot.navigateTo("Search.qml", {}, state)
        } else if (item.id === "continue_watching") {
            hubRoot.navigateTo("Items.qml", {
                listType: "continue_watching",
                title: "Continue Watching",
                libraryName: "Continue Watching",
                sectionIcon: "ondemand"
            }, state)
        } else if (item.id === "movies" || item.id === "tv_shows" || item.id === "extra_lib") {
            if (item.library && item.library.sectionId) {
                hubRoot.navigateTo("Library.qml", {
                    libraryName: item.library.title,
                    sectionId: item.library.sectionId,
                    sectionType: item.library.sectionType
                }, state)
            } else {
                hubRoot.navigateTo("Items.qml", {
                    listType: "recently_added",
                    title: item.label,
                    libraryName: item.label,
                    sectionIcon: item.id === "tv_shows" ? "tv" : "movies"
                }, state)
            }
        } else if (item.id === "hd") {
            hubRoot.navigateTo("Items.qml", {
                listType: "hd_items",
                title: "HD On Demand",
                libraryName: "HD",
                sectionIcon: "movies"
            }, state)
        } else if (item.id === "kids") {
            hubRoot.navigateTo("Items.qml", {
                listType: "kids_items",
                title: "Kids & Family",
                libraryName: "Kids",
                sectionIcon: "kids"
            }, state)
        } else if (item.id === "collections") {
            hubRoot.navigateTo("Items.qml", {
                listType: "all_collections",
                title: "Collections",
                libraryName: "Collections",
                sectionIcon: "folder"
            }, state)
        } else if (item.id === "youtube") {
            hubRoot.openShellView("modules/youtube/views/Root.qml", {})
        } else if (item.id === "recently_added") {
            hubRoot.navigateTo("Items.qml", {
                listType: "recently_added",
                title: "Recently Added",
                libraryName: "Recently Added",
                sectionIcon: "star"
            }, state)
        } else if (item.id === "live_tv") {
            hubRoot.navigateTo("LiveChannels.qml", {
                libraryName: "Live TV"
            }, state)
        } else if (item.id === "saved_searches") {
            hubRoot.navigateTo("SavedSearches.qml", {}, state)
        } else if (item.id === "genres") {
            hubRoot.navigateTo("Items.qml", {
                listType: "all_genres",
                title: "Genres",
                libraryName: "Genres",
                sectionIcon: "ondemand"
            }, state)
        } else if (item.id === "playlists") {
            hubRoot.navigateTo("Items.qml", {
                listType: "all_playlists",
                title: "Playlists",
                libraryName: "Playlists",
                sectionIcon: "folder"
            }, state)
        } else if (item.id === "studios") {
            hubRoot.navigateTo("Items.qml", {
                listType: "all_studios",
                title: "Networks & Studios",
                libraryName: "Networks & Studios",
                sectionIcon: "tv"
            }, state)
        } else if (item.id === "switch_profile") {
            plexBackend.load_users_from_cache()
            hubRoot.navigateTo("UserSelect.qml", { reauth: true }, state)
        } else if (item.id === "switch_server") {
            hubRoot.navigateTo("ServerSelect.qml", {
                servers: switchableServers,
                switching: true
            }, state)
        } else if (item.id === "settings") {
            hubRoot.navigateTo("OnDemandSettings.qml", {}, state)
        } else if (item.id === "classic_quit") {
            classicQuitModal.open(0)
        }
    }

    Connections {
        target: plexBackend

        function onLibrariesLoaded(items) {
            hubRoot.errorMsg = ""
            hubRoot.rawLibraries = items || []
            hubRoot.librariesLoadedFlag = true
            hubRoot.buildHubPills(hubRoot.rawLibraries)
        }

        function onErrorOccurred(msg) {
            console.log("[OnDemandHub] Error: " + msg)
            hubRoot.errorMsg = msg
        }

        function onUserPinRequired(userId, wrongPin) {
            hubRoot.replaceWith("ProfilePin.qml", {
                userId: userId,
                title: hubRoot.userName,
                reauth: true,
                wrongPin: wrongPin
            })
        }
    }

    Timer {
        interval: 7000
        repeat: true
        running: hubRoot.featuredPool.length > 1
        onTriggered: hubRoot.barkerIndex = (hubRoot.barkerIndex + 1) % hubRoot.featuredPool.length
    }

    Component.onCompleted: {
        serverName = plexBackend.get_active_server_name()
        userName = plexBackend.get_active_user_name()
        switchableServers = plexBackend.get_switchable_servers()
        autostartSession = appCore ? appCore.isAutostartSession() : false
        buildHubPills([])
        plexBackend.load_libraries()
        if (typeof moduleRoot !== "undefined" && moduleRoot)
            moduleRoot.refreshFeatured()
    }

    focus: true

    Keys.onPressed: function(event) {
        if (classicQuitModal.visible) return
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            classicQuitModal.open(0)
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: "On Demand"
        sectionIcon: "ondemand"
        infoTitle: hubRoot.errorMsg !== ""
                   ? "Connection Notice"
                   : (hubRoot.focusedPill ? hubRoot.focusedPill.label : "On Demand")
        infoDescription: hubRoot.errorMsg !== ""
                         ? hubRoot.errorMsg
                         : (hubRoot.focusedPill ? hubRoot.focusedPill.description : "Browse your Plex library On Demand.")
        pipImageUrl: hubRoot.currentBarker
                     ? (hubRoot.currentBarker.artUrl || hubRoot.currentBarker.thumbUrl || "") : ""
        pipCaptionTitle: hubRoot.currentBarker ? (hubRoot.currentBarker.title || "") : ""
        pipCaptionSubtitle: hubRoot.currentBarker && typeof moduleRoot !== "undefined" && moduleRoot
                            ? moduleRoot.formatMetadataLine(hubRoot.currentBarker) : ""
        pipShowCaption: true
        footerHint: (root.hints.select || "[ENTER]") + " Select   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Menu"
        footerRightText: hubRoot.serverName + (hubRoot.userName ? " \u2022 " + hubRoot.userName : "")

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: hubRoot.menuPills
            active: !classicQuitModal.visible
            onItemActivated: function(item, idx) { hubRoot.activatePill(item, idx) }
        }
    }

    ComcastModal {
        id: classicQuitModal
        anchors.fill: parent
        title: "System & Exit"
        subtitle: hubRoot.serverName + (hubRoot.userName ? " \u2022 " + hubRoot.userName : "")
        buttons: hubRoot.autostartSession
                 ? [
                     { label: "Classic 240-MP Module Menu", action: "classic_menu" },
                     { label: "System Settings", action: "system_settings" },
                     { label: "Power Off", action: "quit" },
                     { label: "Reboot", action: "reboot" },
                     { label: "Exit to Terminal", action: "terminal" },
                     { label: "Cancel", action: "cancel" }
                   ]
                 : [
                     { label: "Classic 240-MP Module Menu", action: "classic_menu" },
                     { label: "System Settings", action: "system_settings" },
                     { label: "Quit 240-MP", action: "quit" },
                     { label: "Cancel", action: "cancel" }
                   ]
        onClosed: hubRoot.forceActiveFocus()
        onActivated: function(action) {
            if (action === "classic_menu") {
                hubRoot.openShellView("views/ModuleList.qml", {})
            } else if (action === "system_settings") {
                hubRoot.openShellView("views/Settings.qml", {})
            } else if (action === "quit") {
                Qt.quit()
            } else if (action === "reboot") {
                Qt.exit(12)
            } else if (action === "terminal") {
                Qt.exit(10)
            }
        }
    }
}
