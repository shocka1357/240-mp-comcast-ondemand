import QtQuick

FocusScope {
    id: moduleRoot

    signal goBack()
    signal navigateTo(string path, var params, var listState)

    property var navParams: ({})
    property var navListState: ({})

    property string moduleId: "com.240mp.youtube"

    property var _moduleInfo: appCore ? appCore.get_module_info(moduleId) : ({})
    property string moduleName: _moduleInfo.name || "YouTube"
    property string moduleIcon: _moduleInfo.icon || ""

    // Mirror Comcast On Demand chrome preferences so YouTube matches the main hub seamlessly
    property string headerBranding: "Plex Classic"
    property string displayFraming: "4:3 Classic"

    function refreshChromeSettings() {
        if (!appCore) return
        var branding = appCore.get_setting("com.240mp.plex", "header_branding")
        headerBranding = (branding === "Comcast Classic") ? "Comcast Classic" : "Plex Classic"
        var framing = appCore.get_setting("com.240mp.plex", "display_framing")
        displayFraming = (framing === "16:9 Expanded") ? "16:9 Expanded" : "4:3 Classic"
    }

    property var navStack: []
    property var currentParams: ({})

    function navigateToView(viewPath, params, fromState) {
        var resolved = Qt.resolvedUrl(viewPath)
        navStack.push({ source: internalLoader.source, params: currentParams, listState: fromState || {} })
        currentParams = params || {}
        internalLoader.setSource(resolved, { "navParams": params || {} })
    }

    // Repoint the list position BACK restores after playlist autoplay advances
    // in place, so exiting the player lands on the last-played item.
    function updateBackListState(state) {
        if (navStack.length === 0) return
        navStack[navStack.length - 1].listState = state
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

    function openShellView(viewPath, params) {
        moduleRoot.navigateTo(viewPath, params || {}, {})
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
            function onGoBack() { moduleRoot.navigateBack() }
            function onUpdateBackListState(state) { moduleRoot.updateBackListState(state) }
            function onOpenShellView(path, params) { moduleRoot.openShellView(path, params) }
        }
    }

    Connections {
        target: appCore
        function onModuleSettingChanged(mid, key, value) {
            if (mid === "com.240mp.plex")
                moduleRoot.refreshChromeSettings()
        }
    }

    Component.onCompleted: {
        refreshChromeSettings()
        navigateToView("Items.qml", {})
    }
}
