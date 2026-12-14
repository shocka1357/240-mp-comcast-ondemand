import QtQuick
import Components
import "../components"

// Comcast On Demand scrollable title directory — handles all Plex browse listTypes,
// updating the live PiP artwork and metallic steel-blue info banner on every move.
FocusScope {
    id: itemListRoot

    property var navParams: ({})
    property var navListState: navParams.navListState || ({})

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property string listType: navParams.listType || ""
    property string listTitle: navParams.title || ""
    property string sectionId: navParams.sectionId || ""
    property string hubKey: navParams.hubKey || ""
    property string ratingKey: navParams.ratingKey || ""
    property string categoryKey: navParams.categoryKey || ""
    property string libraryName: navParams.libraryName || ""
    property string folderKey: navParams.folderKey || ""
    property string folderTrail: navParams.folderTrail || ""
    property string sectionIcon: navParams.sectionIcon || "movies"

    property var items: []
    property bool isLoading: false
    property string errorMessage: ""

    // Letter quick-jump sidebar
    property bool folderLetterNav: false
    readonly property bool showLetterNav: listType === "library_all"
                                          || listType === "hd_items"
                                          || listType === "kids_items"
                                          || listType === "unwatched"
                                          || (listType === "folders" && folderLetterNav)
    property bool letterNavActive: false
    property var letterIndex: []

    // Curated sets (collections / playlists) offer Play All / Shuffle / Write NFC Card header pills
    readonly property bool canQueue: listType === "playlist_items" || listType === "collection_items"
    readonly property var queueItems: canQueue
        ? items.filter(function(i) { return i && i.ratingKey }) : []
    readonly property bool showQueueActions: canQueue && (queueItems.length > 1 || (queueItems.length === 1 && queueItems[0].type === "show"))
    property var headerActions: !showQueueActions ? []
        : [{ action: "play_all", label: "Play All" },
           { action: "shuffle",  label: "Shuffle" }]
          .concat(cardWriter.available ? [{ action: "write_card", label: "Write NFC Card" }] : [])

    // Focus zone: "actions" (header action pills) | "list" (item list) | "letters" (A-Z sidebar)
    property string focusZone: "list"
    property int actionIndex: 0

    readonly property var focusedItem: (focusZone === "list" && itemList.currentIndex >= 0 && itemList.currentIndex < items.length)
                                       ? items[itemList.currentIndex] : null

    function bucket(text) {
        var ch = text.charAt(0).toUpperCase()
        return (ch >= 'A' && ch <= 'Z') ? ch : '#'
    }

    function bucketRank(key) {
        return key === '#' ? 0 : key.charCodeAt(0)
    }

    function sortKey(item) {
        if (listType === "folders") return bucket((item && item.title) || "")
        var sortTitle = (item && item.titleSort) || ""
        var t = (sortTitle || (item && item.title) || "").toLowerCase()
        if (!sortTitle) {
            var articles = ["the ", "a ", "an "]
            for (var i = 0; i < articles.length; i++) {
                if (t.indexOf(articles[i]) === 0) { t = t.substring(articles[i].length); break }
            }
        }
        return bucket(t)
    }

    function letterNavUsable(itemArr) {
        if (itemArr.length === 0) return false
        var distinct = 1
        var prev = sortKey(itemArr[0])
        for (var i = 1; i < itemArr.length; i++) {
            var key = sortKey(itemArr[i])
            if (bucketRank(key) < bucketRank(prev)) return false
            if (key !== prev) distinct++
            prev = key
        }
        return distinct > 1
    }

    function buildLetterIndex(itemArr) {
        var seen = {}
        var result = []
        for (var i = 0; i < itemArr.length; i++) {
            var letter = sortKey(itemArr[i])
            if (!seen[letter]) {
                seen[letter] = true
                result.push({ letter: letter, firstIndex: i })
            }
        }
        result.sort(function(a, b) {
            if (a.letter === '#') return -1
            if (b.letter === '#') return 1
            return a.letter < b.letter ? -1 : 1
        })
        return result
    }

    function syncLetterToItem() {
        if (letterIndex.length === 0 || items.length === 0) return
        var curLetter = sortKey(items[Math.max(0, Math.min(itemList.currentIndex, items.length - 1))])
        for (var i = 0; i < letterIndex.length; i++) {
            if (letterIndex[i].letter === curLetter) {
                letterList.currentIndex = i
                letterList.positionViewAtIndex(i, ListView.Contain)
                break
            }
        }
    }

    function finishLoad(loadedItems) {
        isLoading = false
        items = loadedItems || []
        if (listType === "folders") {
            folderLetterNav = letterNavUsable(items)
            letterIndex = folderLetterNav ? buildLetterIndex(items) : []
        } else if (showLetterNav) {
            letterIndex = buildLetterIndex(items)
        } else {
            letterIndex = []
        }
        if (items.length > 0) {
            var restore = (navListState.currentIndex !== undefined) ? navListState.currentIndex : 0
            itemList.currentIndex = Math.max(0, Math.min(restore, items.length - 1))
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
        }
    }

    function rowTitle(item) {
        if (!item) return ""
        if (item.type === "folder") return (item.title || "") + "/"
        if (item.type === "episode" && item.grandparentTitle) {
            return item.grandparentTitle + " \u2014 " + (item.title || "")
        }
        var base = item.title || ""
        if (item.editionTitle) base += " (" + item.editionTitle + ")"
        if ((item.type === "genre_item" || item.type === "studio_item") && item.librarySectionTitle
            && (listType === "all_genres" || listType === "all_studios")) {
            return base + " (" + item.librarySectionTitle + ")"
        }
        return base
    }

    function rowPrefix(item) {
        if (!item) return ""
        if (item.type === "episode") {
            var s = (item.parentIndex != null) ? ("S" + item.parentIndex) : ""
            var e = (item.index != null && item.index > 0) ? ("E" + item.index) : ""
            return (s || e) ? (s + e) : ""
        }
        return ""
    }

    function rowRightText(item) {
        if (!item) return ""
        if (item.type === "collection" || item.type === "playlist") {
            if (item.leafCount > 0) return item.leafCount + (item.leafCount === 1 ? " Title" : " Titles")
            return ""
        }
        if (item.type === "show") {
            if (item.leafCount > 0) return item.leafCount + " Eps"
            return item.year ? String(item.year) : ""
        }
        if (item.durationDisplay && item.duration > 0) return item.durationDisplay
        return item.year ? String(item.year) : ""
    }

    function rowProgress(item) {
        if (!item || !item.viewOffset || !item.duration || item.duration <= 0) return 0.0
        return Math.min(1.0, Math.max(0.0, item.viewOffset / item.duration))
    }

    function activateHeaderAction(act) {
        if (!act) return
        if (act.action === "write_card") {
            cardWriter.open()
            return
        }
        itemListRoot.navigateTo("QueuePlay.qml", {
            queueItems: queueItems,
            shuffle: act.action === "shuffle",
            title: listTitle,
            libraryName: libraryName
        }, { currentIndex: itemList.currentIndex })
    }

    function selectItem() {
        var item = items[itemList.currentIndex]
        if (!item) return
        var st = { currentIndex: itemList.currentIndex }

        if (item.type === "folder") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "folders",
                title: item.title,
                sectionId: sectionId,
                folderKey: item.folderKey,
                folderTrail: (folderTrail !== "" ? folderTrail + " / " : "") + item.title,
                libraryName: libraryName,
                sectionIcon: "folder"
            }, st)
            return
        }

        if (listType === "hubs") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "hub_items",
                title: item.title,
                hubKey: item.hubKey || item.key,
                libraryName: libraryName,
                sectionIcon: sectionIcon
            }, st)
            return
        }

        if (listType === "collections" || listType === "all_collections") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "collection_items",
                title: item.title,
                ratingKey: item.ratingKey,
                libraryName: item.librarySectionTitle || libraryName,
                sectionIcon: "folder"
            }, st)
            return
        }

        if (listType === "playlists" || listType === "all_playlists") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "playlist_items",
                title: item.title,
                ratingKey: item.ratingKey,
                libraryName: libraryName,
                sectionIcon: "folder"
            }, st)
            return
        }

        if (listType === "categories") {
            var catKey = (item.filterType === "boolean") ? item.key + "=1" : item.key
            itemListRoot.navigateTo("Items.qml", {
                listType: "category_items",
                title: item.title,
                sectionId: sectionId,
                categoryKey: catKey,
                libraryName: libraryName,
                sectionIcon: sectionIcon
            }, st)
            return
        }

        if (item.type === "studio_item") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "studio_items",
                title: item.title,
                sectionId: item._sectionId || sectionId,
                categoryKey: item.ratingKey || item.key,
                libraryName: item.librarySectionTitle || libraryName,
                sectionIcon: "tv"
            }, st)
            return
        }

        if (item.type === "genre_item") {
            itemListRoot.navigateTo("Items.qml", {
                listType: "category_items",
                title: item.title,
                sectionId: item._sectionId || sectionId,
                categoryKey: (item._filterKey || "genre") + "=" + encodeURIComponent(item.ratingKey),
                libraryName: item.librarySectionTitle || libraryName,
                sectionIcon: sectionIcon
            }, st)
            return
        }

        if (item.type === "show") {
            itemListRoot.navigateTo("ItemShow.qml", {
                item: item,
                libraryName: libraryName || item.librarySectionTitle || "TV Shows"
            }, st)
            return
        }

        itemListRoot.navigateTo("Item.qml", {
            item: item,
            libraryName: libraryName || item.librarySectionTitle || "On Demand"
        }, st)
    }

    Connections {
        target: plexBackend

        function onItemsLoaded(loadedItems) {
            var consuming = ["library_all", "hub_items", "collection_items", "playlist_items",
                             "category_items", "continue_watching", "hd_items", "kids_items",
                             "recently_added", "unwatched", "studio_items"]
            if (consuming.indexOf(itemListRoot.listType) >= 0)
                itemListRoot.finishLoad(loadedItems)
        }

        function onContinueWatchingLoaded(loadedItems) {
            if (itemListRoot.listType === "continue_watching")
                itemListRoot.finishLoad(loadedItems)
        }

        function onHubsLoaded(loadedHubs) {
            if (itemListRoot.listType === "hubs")
                itemListRoot.finishLoad(loadedHubs)
        }

        function onCollectionsLoaded(loadedItems) {
            if (itemListRoot.listType === "collections" || itemListRoot.listType === "all_collections")
                itemListRoot.finishLoad(loadedItems)
        }

        function onPlaylistsLoaded(loadedItems) {
            if (itemListRoot.listType === "playlists" || itemListRoot.listType === "all_playlists")
                itemListRoot.finishLoad(loadedItems)
        }

        function onFolderLoaded(loadedItems) {
            if (itemListRoot.listType === "folders")
                itemListRoot.finishLoad(loadedItems)
        }

        function onCategoriesLoaded(loadedItems) {
            if (itemListRoot.listType === "categories" || itemListRoot.listType === "studios"
                || itemListRoot.listType === "all_studios" || itemListRoot.listType === "all_genres")
                itemListRoot.finishLoad(loadedItems)
        }

        function onErrorOccurred(msg) {
            if (itemListRoot.listType !== "") {
                itemListRoot.isLoading = false
                itemListRoot.errorMessage = msg
            }
        }
    }

    Component.onCompleted: {
        isLoading = true
        errorMessage = ""
        if (listType === "library_all") plexBackend.load_library_all(sectionId)
        else if (listType === "unwatched") plexBackend.load_unwatched(sectionId)
        else if (listType === "hub_items") plexBackend.load_items_for_hub(hubKey)
        else if (listType === "hubs") plexBackend.load_section_hubs(sectionId)
        else if (listType === "collections") plexBackend.load_collections(sectionId)
        else if (listType === "all_collections") plexBackend.load_all_collections()
        else if (listType === "collection_items") plexBackend.load_collection_items(ratingKey)
        else if (listType === "playlists") plexBackend.load_playlists(sectionId)
        else if (listType === "all_playlists") plexBackend.load_all_playlists()
        else if (listType === "playlist_items") plexBackend.load_playlist_items(ratingKey)
        else if (listType === "categories") plexBackend.load_categories(sectionId)
        else if (listType === "category_items") plexBackend.load_category_items(sectionId, categoryKey)
        else if (listType === "studios") plexBackend.load_studios(sectionId)
        else if (listType === "all_studios") plexBackend.load_studios("")
        else if (listType === "studio_items") plexBackend.load_studio_items(sectionId, categoryKey)
        else if (listType === "all_genres") plexBackend.load_all_genres()
        else if (listType === "folders") plexBackend.load_folder(sectionId, folderKey)
        else if (listType === "continue_watching") plexBackend.load_continue_watching()
        else if (listType === "hd_items") plexBackend.load_hd_items()
        else if (listType === "kids_items") plexBackend.load_kids_items()
        else if (listType === "recently_added") plexBackend.load_recently_added()
    }

    focus: true

    Keys.onPressed: function(event) {
        if (cardWriter.visible) return

        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
            if (focusZone === "letters") {
                focusZone = "list"
                letterNavActive = false
            } else {
                goBack()
            }
            event.accepted = true
            return
        }

        if (focusZone === "actions") {
            if (event.key === Qt.Key_Left) {
                actionIndex = (actionIndex - 1 + headerActions.length) % headerActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                actionIndex = (actionIndex + 1) % headerActions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                if (items.length > 0) focusZone = "list"
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                activateHeaderAction(headerActions[actionIndex])
                event.accepted = true
            }
            return
        }

        if (focusZone === "letters") {
            if (event.key === Qt.Key_Up && letterIndex.length > 0) {
                letterList.currentIndex = (letterList.currentIndex - 1 + letterIndex.length) % letterIndex.length
                letterList.positionViewAtIndex(letterList.currentIndex, ListView.Contain)
                itemList.currentIndex = letterIndex[letterList.currentIndex].firstIndex
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Beginning)
                event.accepted = true
            } else if (event.key === Qt.Key_Down && letterIndex.length > 0) {
                letterList.currentIndex = (letterList.currentIndex + 1) % letterIndex.length
                letterList.positionViewAtIndex(letterList.currentIndex, ListView.Contain)
                itemList.currentIndex = letterIndex[letterList.currentIndex].firstIndex
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Beginning)
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                focusZone = "list"
                letterNavActive = false
                event.accepted = true
            }
            return
        }

        // Main list zone
        if (event.key === Qt.Key_Up) {
            if (items.length === 0) return
            if (itemList.currentIndex > 0) {
                itemList.currentIndex--
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
                syncLetterToItem()
            } else if (headerActions.length > 0) {
                focusZone = "actions"
            } else {
                itemList.currentIndex = items.length - 1
                itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
                syncLetterToItem()
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            if (items.length === 0) return
            if (itemList.currentIndex < items.length - 1) {
                itemList.currentIndex++
            } else if (headerActions.length > 0) {
                focusZone = "actions"
                event.accepted = true
                return
            } else {
                itemList.currentIndex = 0
            }
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_PageDown && items.length > 0) {
            itemList.currentIndex = Math.min(items.length - 1, itemList.currentIndex + 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_PageUp && items.length > 0) {
            itemList.currentIndex = Math.max(0, itemList.currentIndex - 6)
            itemList.positionViewAtIndex(itemList.currentIndex, ListView.Contain)
            syncLetterToItem()
            event.accepted = true
        } else if (event.key === Qt.Key_Right && showLetterNav && letterIndex.length > 0) {
            syncLetterToItem()
            focusZone = "letters"
            letterNavActive = true
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            selectItem()
            event.accepted = true
        }
    }

    ComcastShell {
        id: shell
        anchors.fill: parent
        sectionTitle: folderTrail !== "" ? folderTrail : (listTitle !== "" ? listTitle : libraryName)
        sectionIcon: itemListRoot.sectionIcon
        infoTitle: {
            if (focusZone === "actions" && headerActions[actionIndex])
                return headerActions[actionIndex].label + " \u2022 " + listTitle
            if (focusedItem) return rowTitle(focusedItem)
            if (errorMessage !== "") return "Unable to Load"
            if (isLoading) return "Loading..."
            return listTitle || libraryName
        }
        infoSubtitle: focusedItem && typeof moduleRoot !== "undefined" && moduleRoot
                      ? moduleRoot.formatMetadataLine(focusedItem) : ""
        infoDescription: {
            if (focusZone === "actions")
                return "Play or shuffle all " + queueItems.length + " titles in this set."
            if (focusedItem) {
                if (focusedItem.summary) return focusedItem.summary
                if (focusedItem.type === "folder") return "Open folder in " + libraryName + "."
                if (focusedItem.type === "genre_item") return "Browse titles in the " + focusedItem.title + " genre."
                if (focusedItem.type === "studio_item") return "Browse titles from " + focusedItem.title + "."
                if (focusedItem.type === "collection") return "View all titles inside this Plex collection."
                if (focusedItem.type === "playlist") return "View and play items in this Plex playlist."
                return libraryName || "Select to view program details and watch."
            }
            if (errorMessage !== "") return errorMessage
            if (isLoading) return "Fetching titles from your Plex Media Server..."
            return "No matching titles were found."
        }
        pipImageUrl: focusedItem ? (focusedItem.artUrl || focusedItem.thumbUrl || "") : ""
        footerHint: (root.hints.select || "[ENTER]") + " Select   "
                    + (root.hints.navigate || "[ARROWS]") + " Move   "
                    + (showLetterNav && letterIndex.length > 0 ? ((root.hints.browse || "[\u25C4\u25BA]") + " A\u2013Z   ") : "")
                    + (root.hints.back || "[ESC]") + " Back"
        footerRightText: items.length > 0
                         ? ("Item " + (itemList.currentIndex + 1) + " of " + items.length)
                         : ""

        Item {
            anchors.fill: parent

            // Optional Play All / Shuffle / Write NFC Card header strip for collections & playlists
            Row {
                id: actionBar
                visible: itemListRoot.headerActions.length > 0
                x: shell.contentMarginX
                y: Math.round(parent.height * 0.036)
                spacing: Math.round(parent.width * 0.016)
                height: visible ? Math.round(parent.height * 0.135) : 0

                Repeater {
                    model: itemListRoot.headerActions
                    ComcastPill {
                        width: Math.round((shell.stageW - shell.contentMarginX * 2 - actionBar.spacing * (itemListRoot.headerActions.length - 1)) / Math.max(2, itemListRoot.headerActions.length))
                        height: actionBar.height
                        text: modelData.label
                        selected: itemListRoot.focusZone === "actions" && itemListRoot.actionIndex === index
                        fontPixelSize: Math.max(10, Math.round(height * 0.45))
                    }
                }
            }

            // Loading / Empty / Error status
            Text {
                visible: itemListRoot.isLoading || itemListRoot.errorMessage !== "" || itemListRoot.items.length === 0
                anchors.centerIn: parent
                width: parent.width * 0.78
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: itemListRoot.isLoading ? "Loading titles from Plex..."
                      : (itemListRoot.errorMessage !== "" ? itemListRoot.errorMessage : "No titles found in this category.")
                color: ComcastTheme.textMuted
                font.family: shell.fontBold
                font.bold: true
                font.pixelSize: Math.max(12, Math.round(parent.height * 0.082))
                style: Text.Raised
                styleColor: ComcastTheme.textShadow
            }

            // Scrollable Comcast On Demand List
            readonly property real listTopY: actionBar.visible
                                             ? (actionBar.y + actionBar.height + Math.round(parent.height * 0.025))
                                             : Math.round(parent.height * 0.036)
            readonly property real bottomReserve: Math.round(parent.height * 0.115)
            readonly property real letterSidebarW: (itemListRoot.showLetterNav && itemListRoot.letterIndex.length > 0)
                                                   ? Math.round(parent.width * 0.056) : 0

            Rectangle {
                visible: !itemListRoot.isLoading && itemListRoot.items.length > 0
                x: shell.contentMarginX
                y: parent.listTopY
                width: parent.width - shell.contentMarginX * 2 - (parent.letterSidebarW > 0 ? parent.letterSidebarW + Math.round(parent.width * 0.014) : 0)
                height: parent.height - parent.listTopY - parent.bottomReserve
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: "#0F2652"
                border.width: 1
                border.color: "#436AA5"
                clip: true

                ListView {
                    id: itemList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: itemListRoot.items
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    readonly property real rowH: Math.max(24, Math.floor(height / (actionBar.visible ? 5 : 6)))

                    delegate: ComcastListRow {
                        width: itemList.width
                        height: itemList.rowH
                        rowIndex: index
                        title: itemListRoot.rowTitle(modelData)
                        prefixText: itemListRoot.rowPrefix(modelData)
                        rightText: itemListRoot.rowRightText(modelData)
                        badgeText: (typeof moduleRoot !== "undefined" && moduleRoot)
                                   ? moduleRoot.formatResolutionBadge(modelData.videoResolution) : ""
                        progressRatio: itemListRoot.rowProgress(modelData)
                        watched: (typeof moduleRoot !== "undefined" && moduleRoot) ? moduleRoot.isWatched(modelData) : false
                        showWatched: (typeof moduleRoot !== "undefined" && moduleRoot) ? moduleRoot.showWatchedIndicators : false
                        selected: itemListRoot.focusZone === "list" && itemList.currentIndex === index
                    }
                }
            }

            // A-Z Quick-Jump Sidebar
            Rectangle {
                visible: !itemListRoot.isLoading && itemListRoot.showLetterNav && itemListRoot.letterIndex.length > 0
                x: parent.width - shell.contentMarginX - parent.letterSidebarW
                y: parent.listTopY
                width: parent.letterSidebarW
                height: parent.height - parent.listTopY - parent.bottomReserve
                radius: Math.max(3, Math.round(shell.stageH * 0.008))
                color: itemListRoot.letterNavActive ? "#1D4282" : "#0F2652"
                border.width: 1
                border.color: itemListRoot.letterNavActive ? ComcastTheme.textYellow : "#436AA5"
                clip: true

                ListView {
                    id: letterList
                    anchors.fill: parent
                    anchors.margins: 2
                    model: itemListRoot.letterIndex
                    clip: true

                    delegate: Item {
                        width: letterList.width
                        height: Math.max(16, Math.floor(letterList.height / Math.min(10, Math.max(1, itemListRoot.letterIndex.length))))

                        Rectangle {
                            anchors.fill: parent
                            radius: 2
                            color: ComcastTheme.pillFillYellow
                            visible: letterList.currentIndex === index && itemListRoot.letterNavActive
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.letter
                            color: (letterList.currentIndex === index && itemListRoot.letterNavActive)
                                   ? ComcastTheme.textSelectedDark
                                   : (letterList.currentIndex === index ? ComcastTheme.textYellow : ComcastTheme.textWhite)
                            font.family: shell.fontBold
                            font.bold: true
                            font.pixelSize: Math.max(9, Math.round(height * 0.62))
                        }
                    }
                }
            }

            // Bottom "More ▼ Choices" / page scroll indicator
            Row {
                visible: !itemListRoot.isLoading && itemListRoot.items.length > (actionBar.visible ? 5 : 6)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.024)
                spacing: Math.round(parent.width * 0.012)

                Text {
                    visible: !itemList.atYBeginning
                    text: "\u25B2"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    text: "More"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.072))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    visible: !itemList.atYEnd
                    text: "\u25BC"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(9, Math.round(shell.bodyH * 0.064))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
                Text {
                    text: "Choices"
                    color: ComcastTheme.textWhite
                    font.family: shell.fontBold
                    font.bold: true
                    font.pixelSize: Math.max(10, Math.round(shell.bodyH * 0.072))
                    style: Text.Raised
                    styleColor: ComcastTheme.textShadow
                }
            }
        }
    }

    NfcCardWriter {
        id: cardWriter
        anchors.fill: parent
        z: 600
        offerShuffle: true
        orderedLabel: "In Order"
        shuffleLabel: "Shuffled"
        cardRef: (itemListRoot.canQueue && itemListRoot.ratingKey !== "")
                 ? "plex://" + (itemListRoot.listType === "collection_items" ? "collection" : "playlist")
                   + "/" + itemListRoot.ratingKey
                 : ""
        cardTitle: itemListRoot.listTitle
                   + (itemListRoot.listType === "collection_items" ? " (Collection)" : " (Playlist)")
        onClosed: itemListRoot.forceActiveFocus()
    }
}
