import QtQuick
import "../components"

FocusScope {
    id: moduleRoot

    // Shell-level signals wired by Main.qml:
    // - goBack leaves the Plex module back to the shell nav stack
    // - navigateTo opens an app-level view (Settings, RemapControls, Update, ModuleList)
    signal goBack()
    signal navigateTo(string path, var params, var listState)

    property var navParams: ({})
    property var navListState: ({})

    // The module's manifest id — the single place it appears in this module's QML.
    property string moduleId: "com.240mp.plex"
    property var _moduleInfo: appCore ? appCore.get_module_info(moduleId) : ({})
    property string moduleName: _moduleInfo.name || "Plex"
    property string moduleIcon: _moduleInfo.icon || ""

    // Live Comcast UI preferences (updated immediately when changed in OnDemandSettings)
    property string headerBranding: "Plex Classic"
    property string displayFraming: "4:3 Classic"
    property bool showWatchedIndicators: false

    // Shared featured artwork pool for PiP barker across menu screens
    property var featuredItems: []
    property bool _featuredRequested: false

    // Cached Plex library list for the active (server, user) scope so returning to
    // Libraries.qml renders the exact same hub layout immediately on frame 0.
    property var cachedLibraries: []
    property string cachedLibrariesScope: ""

    function clearCachedLibraries() {
        cachedLibraries = []
        cachedLibrariesScope = ""
    }

    function refreshSettings() {
        if (!appCore) return
        var branding = appCore.get_setting(moduleId, "header_branding")
        headerBranding = (branding === "Comcast Classic") ? "Comcast Classic" : "Plex Classic"
        var framing = appCore.get_setting(moduleId, "display_framing")
        displayFraming = (framing === "16:9 Expanded") ? "16:9 Expanded" : "4:3 Classic"
        var watched = appCore.get_setting(moduleId, "watched_indicators")
        showWatchedIndicators = (watched === true || watched === "ON")
    }

    function refreshFeatured() {
        if (!plexBackend) return
        if (_featuredRequested && featuredItems.length > 0) return
        _featuredRequested = true
        plexBackend.load_featured()
    }

    // Single definition of "watched" for every list in the module.
    function isWatched(item) {
        if (!showWatchedIndicators || !item) return false
        if (item.leafCount > 0) return item.viewedLeafCount >= item.leafCount
        return item.viewCount > 0
    }

    // Helper for formatting media metadata lines consistently across Comcast views
    function formatMetadataLine(item) {
        if (!item) return ""
        var parts = []
        if (item.contentRating) parts.push(item.contentRating)
        if (item.year) parts.push(String(item.year))
        if (item.type === "show" && item.leafCount > 0) {
            parts.push(item.leafCount + (item.leafCount === 1 ? " Episode" : " Episodes"))
        } else if (item.durationDisplay) {
            parts.push(item.durationDisplay)
        }
        var res = formatResolutionBadge(item.videoResolution)
        if (res !== "") parts.push(res)
        return parts.join(" \u2022 ")
    }

    function formatResolutionBadge(res) {
        if (!res) return ""
        var r = String(res).toLowerCase()
        if (r === "4k" || r === "2160") return "4K"
        if (r === "8k") return "8K"
        if (r === "1080" || r === "720") return "HD"
        return ""
    }

    // Internal navigation stack
    property var navStack: []
    property var currentParams: ({})

    function navigateToView(viewPath, params, fromState) {
        var resolved = Qt.resolvedUrl(viewPath)
        navStack.push({ source: internalLoader.source, params: currentParams, listState: fromState || {} })
        currentParams = params || {}
        internalLoader.setSource(resolved, { "navParams": params || {} })
    }

    function replaceWith(viewPath, params) {
        var resolved = Qt.resolvedUrl(viewPath)
        currentParams = params || {}
        internalLoader.setSource(resolved, { "navParams": params || {} })
    }

    function updateBackItem(item) {
        if (navStack.length === 0) return
        var top = navStack[navStack.length - 1]
        top.params = Object.assign({}, top.params, { item: item })
    }

    function navigateBack() {
        if (navStack.length === 0) {
            moduleRoot.goBack()
            return
        }
        var prev = navStack.pop()
        if (!prev.source || prev.source.toString() === "") {
            moduleRoot.goBack()
            return
        }
        var restored = Object.assign({}, prev.params)
        restored.navListState = prev.listState || {}
        currentParams = restored
        internalLoader.setSource(prev.source, { "navParams": restored })
    }

    function openShellView(viewPath, params, returnState) {
        moduleRoot.navigateTo(viewPath, params || {}, returnState || {})
    }

    // Solid Comcast navy backdrop so internal view swaps never flash an empty frame.
    Rectangle {
        anchors.fill: parent
        color: ComcastTheme.bodyTop
    }

    Loader {
        id: internalLoader
        anchors.fill: parent
        focus: true
        onLoaded: { if (item) item.forceActiveFocus() }

        Connections {
            target: internalLoader.item
            ignoreUnknownSignals: true
            function onNavigateTo(path, params, listState) { moduleRoot.navigateToView(path, params, listState) }
            function onReplaceWith(path, params) { moduleRoot.replaceWith(path, params) }
            function onGoBack() { moduleRoot.navigateBack() }
            function onUpdateBackItem(item) { moduleRoot.updateBackItem(item) }
            function onOpenShellView(path, params) {
                var returnState = {}
                if (internalLoader.source.toString().indexOf("Libraries.qml") >= 0) {
                    returnState = {
                        returnToHub: true,
                        hubIndex: (internalLoader.item && internalLoader.item.currentPillIndex !== undefined)
                                  ? internalLoader.item.currentPillIndex : 0,
                        hubItemId: (internalLoader.item && internalLoader.item.currentPillId !== undefined)
                                   ? internalLoader.item.currentPillId : ""
                    }
                }
                moduleRoot.openShellView(path, params, returnState)
            }
        }
    }

    Connections {
        target: appCore
        function onModuleSettingChanged(mid, key, value) {
            if (mid !== moduleRoot.moduleId) return
            moduleRoot.refreshSettings()
        }
    }

    Connections {
        target: plexBackend
        function onFeaturedLoaded(items) {
            moduleRoot.featuredItems = items || []
        }
        function onAuthSuccess() {
            moduleRoot.clearCachedLibraries()
            moduleRoot.featuredItems = []
            moduleRoot._featuredRequested = false
        }
        function onLogoutComplete() {
            moduleRoot.clearCachedLibraries()
            moduleRoot.featuredItems = []
            moduleRoot._featuredRequested = false
            moduleRoot.navStack = []
            moduleRoot.navigateToView("PinAuth.qml", {})
        }
        function onAuthRevoked() {
            moduleRoot.clearCachedLibraries()
            moduleRoot.featuredItems = []
            moduleRoot._featuredRequested = false
            moduleRoot.navStack = []
            moduleRoot.navigateToView("PinAuth.qml", {})
        }
    }

    Component.onCompleted: {
        refreshSettings()
        plexBackend.reset_device_check()
        var state = plexBackend.get_auth_state()

        // NFC card deep-link: strictly ahead of and exclusive of the auth/user gate.
        if (navParams.cardRef) {
            navigateToView("CardPlay.qml", {
                cardRef:    navParams.cardRef,
                cardMode:   navParams.cardMode  || "",
                cardTitle:  navParams.cardTitle || "",
                authState:  state,
                pendingPin: plexBackend.pending_pin_user()
            })
            return
        }

        // Deferred profile PIN prompt from app Settings.
        var pendingPin = plexBackend.pending_pin_user()
        if (state === "authed" && pendingPin !== "") {
            navigateToView("ProfilePin.qml", { userId: pendingPin, reauth: true })
        } else if (state === "authed") {
            if (navListState && navListState.returnToHub) {
                navigateToView("Libraries.qml", {
                    navListState: {
                        currentIndex: navListState.hubIndex || 0,
                        itemId: navListState.hubItemId || ""
                    }
                })
            } else {
                var autoSignIn = appCore.get_setting(moduleId, "auto_sign_in")
                if (autoSignIn !== true && autoSignIn !== "ON") {
                    plexBackend.load_users_from_cache()
                    navigateToView("UserSelect.qml", { reauth: true })
                } else {
                    navigateToView("Libraries.qml", {})
                }
            }
        } else if (state === "needs_user") {
            plexBackend.load_users_from_cache()
            navigateToView("UserSelect.qml", {})
        } else {
            navigateToView("PinAuth.qml", {})
        }
    }
}
