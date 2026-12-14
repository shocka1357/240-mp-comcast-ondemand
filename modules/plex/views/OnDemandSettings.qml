import QtQuick
import "../components"

// Comcast On Demand Settings — Plex preferences, Header Branding, Display Framing,
// plus direct access to 240-MP System Settings, Remap Controls, Updates, Classic Menu, and Quit.
FocusScope {
    id: settingsViewRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal openShellView(string path, var params)
    signal goBack()

    readonly property string moduleId: (typeof moduleRoot !== "undefined" && moduleRoot)
                                       ? moduleRoot.moduleId : "com.240mp.plex"

    property string headerBranding: "Plex Classic"
    property string displayFraming: "4:3 Classic"
    property string videoQuality: "auto"
    property bool autoSignIn: false
    property string resumePlayback: "ask"
    property bool autoplayNext: false
    property bool watchedIndicators: false
    property string skipCredits: "off"
    property bool hasPlexPass: false
    property bool autostartSession: false
    property string serverName: ""
    property string userName: ""

    readonly property var qualityOptions: [
        { id: "auto", label: "Direct Play" },
        { id: "8000", label: "8 Mbps" },
        { id: "4000", label: "4 Mbps" },
        { id: "2000", label: "2 Mbps" }
    ]
    readonly property var resumeOptions: [
        { id: "ask", label: "Ask" },
        { id: "yes", label: "Always" }
    ]
    readonly property var skipOptions: [
        { id: "off", label: "Off" },
        { id: "auto", label: "Auto" },
        { id: "button", label: "Button" }
    ]

    function labelFor(list, id) {
        for (var i = 0; i < list.length; i++)
            if (list[i].id === id) return list[i].label
        return list.length > 0 ? list[0].label : ""
    }

    function nextOptionId(list, currentId) {
        var idx = 0
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === currentId) { idx = i; break }
        }
        return list[(idx + 1) % list.length].id
    }

    function loadAllSettings() {
        if (appCore) {
            var b = appCore.get_setting(moduleId, "header_branding")
            headerBranding = (b === "Comcast Classic") ? "Comcast Classic" : "Plex Classic"
            var f = appCore.get_setting(moduleId, "display_framing")
            displayFraming = (f === "16:9 Expanded") ? "16:9 Expanded" : "4:3 Classic"
            videoQuality = appCore.get_setting(moduleId, "video_quality") || "auto"
            var as = appCore.get_setting(moduleId, "auto_sign_in")
            autoSignIn = (as === true || as === "ON")
            resumePlayback = appCore.get_setting(moduleId, "resume_playback") || "ask"
            var ap = appCore.get_setting(moduleId, "autoplay_next_episode")
            autoplayNext = (ap === true || ap === "ON")
            var wi = appCore.get_setting(moduleId, "watched_indicators")
            watchedIndicators = (wi === true || wi === "ON")
            skipCredits = appCore.get_setting(moduleId, "skip_credits") || "off"
            autostartSession = appCore.isAutostartSession()
        }
        if (plexBackend) {
            hasPlexPass = plexBackend.has_plex_pass()
            serverName = plexBackend.get_active_server_name()
            userName = plexBackend.get_active_user_name()
        }
    }

    readonly property var settingsPills: {
        var pills = []
        pills.push({
            id: "header_branding",
            label: "Header Branding",
            value: headerBranding === "Comcast Classic" ? "Comcast" : "Plex",
            description: "Switch the top-left header logo between Plex Classic (plex>) and Comcast Classic."
        })
        pills.push({
            id: "display_framing",
            label: "Display Framing",
            value: displayFraming === "16:9 Expanded" ? "16:9" : "4:3",
            description: "Keep the classic 4:3 centered stage on widescreen TVs or expand edge-to-edge."
        })
        pills.push({
            id: "video_quality",
            label: "Video Quality",
            value: labelFor(qualityOptions, videoQuality),
            description: "Select Direct Play or cap Plex transcode bitrate for lower-bandwidth links."
        })
        pills.push({
            id: "auto_sign_in",
            label: "Auto Sign In",
            value: autoSignIn ? "ON" : "OFF",
            description: "Skip profile selection at startup and sign straight into the active Plex profile."
        })
        pills.push({
            id: "resume_playback",
            label: "Resume Prompt",
            value: labelFor(resumeOptions, resumePlayback),
            description: "Ask before resuming in-progress items or always resume automatically."
        })
        pills.push({
            id: "autoplay_next_episode",
            label: "Autoplay Next",
            value: autoplayNext ? "ON" : "OFF",
            description: "Automatically advance to the next episode in a season when one finishes."
        })
        pills.push({
            id: "watched_indicators",
            label: "Watched Marks",
            value: watchedIndicators ? "ON" : "OFF",
            description: "Show watched checkmarks and unwatched episode counts in lists."
        })
        if (hasPlexPass) {
            pills.push({
                id: "skip_credits",
                label: "Skip Intro/Credits",
                value: labelFor(skipOptions, skipCredits),
                description: "Plex Pass marker skip mode: Off, Auto-skip, or Show OSD Skip Button."
            })
        }
        pills.push({
            id: "youtube_settings",
            label: "YouTube Settings",
            description: "Configure YouTube resolution, resume prompt, autoplay, Shorts filter, and history."
        })
        pills.push({
            id: "system_settings",
            label: "System Settings",
            description: "Open 240-MP System Settings (Auto Crop, Video Levels, Screen Saver, Modules)."
        })
        pills.push({
            id: "remap_controls",
            label: "Remap Controls",
            description: "Bind additional remote control or keyboard buttons to navigation actions."
        })
        pills.push({
            id: "app_update",
            label: "App Update",
            description: "Check GitHub Releases for a newer version of 240-MP Comcast On Demand."
        })
        pills.push({
            id: "classic_menu",
            label: "Classic 240-MP Menu",
            description: "Switch to the classic VCR module list (Local Files, Ambient Mode, Weather, NFC)."
        })
        pills.push({
            id: "sign_out",
            label: "Sign Out of Plex",
            description: "Unlink this device from your Plex account and return to PIN pairing."
        })
        pills.push({
            id: "quit",
            label: "Quit 240-MP",
            description: autostartSession
                         ? "Power off, reboot, or exit to terminal."
                         : "Exit 240-MP cleanly."
        })
        return pills
    }

    function activatePill(item) {
        if (!item) return
        if (item.id === "header_branding") {
            headerBranding = (headerBranding === "Plex Classic") ? "Comcast Classic" : "Plex Classic"
            appCore.save_setting(moduleId, "header_branding", headerBranding)
        } else if (item.id === "display_framing") {
            displayFraming = (displayFraming === "4:3 Classic") ? "16:9 Expanded" : "4:3 Classic"
            appCore.save_setting(moduleId, "display_framing", displayFraming)
        } else if (item.id === "video_quality") {
            videoQuality = nextOptionId(qualityOptions, videoQuality)
            appCore.save_setting(moduleId, "video_quality", videoQuality)
        } else if (item.id === "auto_sign_in") {
            autoSignIn = !autoSignIn
            appCore.save_setting(moduleId, "auto_sign_in", autoSignIn)
        } else if (item.id === "resume_playback") {
            resumePlayback = nextOptionId(resumeOptions, resumePlayback)
            appCore.save_setting(moduleId, "resume_playback", resumePlayback)
        } else if (item.id === "autoplay_next_episode") {
            autoplayNext = !autoplayNext
            appCore.save_setting(moduleId, "autoplay_next_episode", autoplayNext)
        } else if (item.id === "watched_indicators") {
            watchedIndicators = !watchedIndicators
            appCore.save_setting(moduleId, "watched_indicators", watchedIndicators)
        } else if (item.id === "skip_credits") {
            skipCredits = nextOptionId(skipOptions, skipCredits)
            appCore.save_setting(moduleId, "skip_credits", skipCredits)
        } else if (item.id === "youtube_settings") {
            settingsViewRoot.openShellView("views/ModuleSettings.qml", { moduleId: "com.240mp.youtube" })
        } else if (item.id === "system_settings") {
            settingsViewRoot.openShellView("views/Settings.qml", {})
        } else if (item.id === "remap_controls") {
            settingsViewRoot.openShellView("views/RemapControls.qml", {})
        } else if (item.id === "app_update") {
            settingsViewRoot.openShellView("views/Update.qml", {})
        } else if (item.id === "classic_menu") {
            settingsViewRoot.openShellView("views/ModuleList.qml", {})
        } else if (item.id === "sign_out") {
            signOutModal.open(1)
        } else if (item.id === "quit") {
            quitModal.open(0)
        }
    }

    Component.onCompleted: {
        loadAllSettings()
        if (navListState.currentIndex !== undefined)
            pillGrid.currentIndex = Math.max(0, Math.min(navListState.currentIndex, settingsPills.length - 1))
    }

    focus: true
    Keys.onPressed: function(event) {
        if (signOutModal.visible || quitModal.visible) return
        if (pillGrid.handleKey(event)) return
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            goBack()
            event.accepted = true
        }
    }

    readonly property var focusedPill: pillGrid.currentItem

    ComcastShell {
        anchors.fill: parent
        sectionTitle: "Settings"
        sectionIcon: "settings"
        infoTitle: focusedPill ? focusedPill.label : "On Demand Settings"
        infoSubtitle: (serverName ? serverName : "Plex") + (userName ? (" \u2022 " + userName) : "")
                      + (root.appVersion ? (" \u2022 " + root.appVersion) : "")
        infoDescription: focusedPill ? focusedPill.description : ""
        footerHint: (root.hints.select || "[ENTER]") + " Toggle / Open   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: "Page " + (pillGrid.currentPage + 1) + " of " + pillGrid.totalPages

        ComcastPillGrid {
            id: pillGrid
            anchors.fill: parent
            items: settingsViewRoot.settingsPills
            active: !signOutModal.visible && !quitModal.visible
            onItemActivated: function(item) { settingsViewRoot.activatePill(item) }
        }
    }

    ComcastModal {
        id: signOutModal
        anchors.fill: parent
        title: "Sign Out of Plex?"
        bodyText: "This will unlink your Plex account from this device. You will need to pair again via plex.tv/link."
        buttons: [
            { label: "Sign Out", action: "confirm" },
            { label: "Cancel", action: "cancel" }
        ]
        onClosed: settingsViewRoot.forceActiveFocus()
        onActivated: function(action) {
            if (action === "confirm") plexBackend.logout()
        }
    }

    ComcastModal {
        id: quitModal
        anchors.fill: parent
        title: "Exit 240-MP?"
        bodyText: settingsViewRoot.autostartSession
                  ? "Choose how to leave 240-MP."
                  : "Are you sure you want to quit 240-MP?"
        buttons: settingsViewRoot.autostartSession
                 ? [
                     { label: "Power Off", action: "quit" },
                     { label: "Reboot", action: "reboot" },
                     { label: "Exit to Terminal", action: "terminal" },
                     { label: "Cancel", action: "cancel" }
                   ]
                 : [
                     { label: "Quit", action: "quit" },
                     { label: "Cancel", action: "cancel" }
                   ]
        onClosed: settingsViewRoot.forceActiveFocus()
        onActivated: function(action) {
            if (action === "quit") Qt.quit()
            else if (action === "reboot") Qt.exit(12)
            else if (action === "terminal") Qt.exit(10)
        }
    }
}
