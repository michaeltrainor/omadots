import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import "views"

ApplicationWindow {
    id: win

    visible: true
    width: 1260
    height: 820
    minimumWidth: 920
    minimumHeight: 620
    title: "Omadots — Omarchy Settings"
    color: Theme.bg

    // App state
    property string activePage: "overview" // "overview" | "settings" | "updates" | "discover" | "bundles"
    property bool grokOpen: true
    property bool paletteOpen: false
    property string paletteInitialQuery: ""

    // Engine-backed reactive data
    property var configs: []
    property var currentConfig: null
    property var currentSections: []
    property var currentBackups: []
    property var currentGit: ({ tracked: false })
    property bool showAllRaw: false
    property string highlightedKey: ""

    property var profileData: null
    property var updatesData: null
    property var pinnedItems: []
    property var pinnedKeyMap: ({})
    property var discoveredCandidates: []
    property bool discoverLoaded: false
    property var bundlesList: []
    property var searchResults: []
    property var aiConfig: ({ baseUrl: "https://api.x.ai/v1", model: "grok-4-fast", hasApiKey: false })

    // Pending Grok actions waiting for fresh context from Engine
    property string _pendingGrokMode: "" // "ask" | "audit"
    property string _pendingGrokPrompt: ""
    property string _pendingSchemaTargetLabel: ""

    // Toast feedback
    property string toastText: ""
    property bool toastError: false
    property bool toastVisible: false

    function showToast(msg, isErr) {
        toastText = String(msg || "")
        toastError = Boolean(isErr)
        toastVisible = true
        toastTimer.restart()
    }

    function categorizedSidebarRows() {
        var rows = []
        var lastCat = ""
        var list = configs || []
        for (var i = 0; i < list.length; i++) {
            var c = list[i]
            if (!c) continue
            var cat = String(c.category || "Custom")
            if (cat !== lastCat) {
                rows.push({ kind: "cat", label: cat })
                lastCat = cat
            }
            rows.push({ kind: "cfg", cfg: c })
        }
        return rows
    }

    function refreshAll() {
        Engine.call("list", ["list"])
        Engine.call("profile", ["profile"])
        Engine.call("updates", ["updates-overview"])
        Engine.call("pins", ["pins"])
        Engine.call("bundles", ["bundles"])
        Engine.call("ai-config-get", ["ai-config-get", "--include-secret"])
    }

    function openConfig(cfgId, focusKey, includeAll) {
        if (!cfgId) return
        highlightedKey = String(focusKey || "")
        showAllRaw = Boolean(includeAll)
        activePage = "settings"
        var argv = ["inspect", "--id", String(cfgId)]
        if (showAllRaw) argv.push("--all")
        Engine.call("inspect", argv)
    }

    function openPage(pageName) {
        activePage = pageName
        if (pageName === "updates") Engine.call("updates", ["updates-overview"])
        else if (pageName === "discover") Engine.call("discover", ["discover"])
        else if (pageName === "bundles") Engine.call("bundles", ["bundles"])
        else if (pageName === "overview") {
            Engine.call("profile", ["profile"])
            Engine.call("pins", ["pins"])
        }
    }

    function triggerGrokAsk(promptText) {
        grokOpen = true
        _pendingGrokMode = "ask"
        _pendingGrokPrompt = String(promptText || "")
        var focusId = (activePage === "settings" && currentConfig) ? String(currentConfig.id) : ""
        Engine.call("grok-context", focusId ? ["grok-context", "--focus", focusId] : ["grok-context"])
    }

    function triggerGrokAudit() {
        grokOpen = true
        _pendingGrokMode = "audit"
        _pendingGrokPrompt = ""
        var focusId = (activePage === "settings" && currentConfig) ? String(currentConfig.id) : ""
        Engine.call("grok-context", focusId ? ["grok-context", "--focus", focusId] : ["grok-context"])
    }

    function triggerGrokSchemaForPath(pathStr, labelStr) {
        grokOpen = true
        _pendingSchemaTargetLabel = labelStr || pathStr
        Engine.call("grok-schema-prompt", ["grok-schema-prompt", "--path", String(pathStr)])
    }

    function triggerGrokSchemaForId(cfgId, labelStr) {
        grokOpen = true
        _pendingSchemaTargetLabel = labelStr || cfgId
        Engine.call("grok-schema-prompt", ["grok-schema-prompt", "--id", String(cfgId)])
    }

    function handleDeepLink(route) {
        if (!route || typeof route !== "object") return
        if (route.configId && String(route.configId) !== "") {
            openConfig(String(route.configId), String(route.key || ""), false)
        } else if (route.page && String(route.page) !== "") {
            openPage(String(route.page))
        }
        if (route.search && String(route.search) !== "") {
            paletteInitialQuery = String(route.search)
            paletteOpen = true
        }
        if (route.openGrok) {
            grokOpen = true
            if (route.grokPrompt && String(route.grokPrompt) !== "") {
                triggerGrokAsk(String(route.grokPrompt))
            }
        }
        if (route.runUpdate) {
            openPage("updates")
            Runner.runCommand("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
        }
    }

    // Keyboard shortcuts
    Shortcut {
        sequences: ["Ctrl+K", "Ctrl+P"]
        onActivated: {
            win.paletteInitialQuery = ""
            win.paletteOpen = !win.paletteOpen
        }
    }
    Shortcut {
        sequence: "Ctrl+G"
        onActivated: win.grokOpen = !win.grokOpen
    }
    Shortcut {
        sequence: "Ctrl+R"
        onActivated: win.refreshAll()
    }

    Timer {
        id: toastTimer
        interval: 3400
        repeat: false
        onTriggered: win.toastVisible = false
    }

    Connections {
        target: Engine
        function onResponseReceived(reqId, opTag, payload) {
            if (!payload || !payload.ok) {
                var err = (payload && payload.error) ? String(payload.error) : (opTag + " failed")
                win.showToast(err, true)
                return
            }

            if (opTag === "list") {
                win.configs = Array.isArray(payload.configs) ? payload.configs : []
            } else if (opTag === "inspect") {
                win.currentConfig = payload.config || null
                win.currentSections = Array.isArray(payload.sections) ? payload.sections : []
                win.currentBackups = Array.isArray(payload.backups) ? payload.backups : []
                win.currentGit = payload.git || ({ tracked: false })
                win.showAllRaw = Boolean(payload.config && payload.config.showingAll)
            } else if (opTag === "set") {
                if (win.activePage === "settings" && payload.config && win.currentConfig && payload.config.id === win.currentConfig.id) {
                    win.currentConfig = payload.config
                    win.currentSections = Array.isArray(payload.sections) ? payload.sections : []
                    win.currentBackups = Array.isArray(payload.backups) ? payload.backups : []
                    win.currentGit = payload.git || ({ tracked: false })
                }
                win.showToast("Saved " + String(payload.savedKey || "setting"), false)
                Engine.call("pins", ["pins"])
                Engine.call("profile", ["profile"])
                if (payload.config && payload.config.id === "omarchy-appearance") {
                    Theme.reload()
                }
            } else if (opTag === "restore") {
                win.currentConfig = payload.config || win.currentConfig
                win.currentSections = Array.isArray(payload.sections) ? payload.sections : []
                win.currentBackups = Array.isArray(payload.backups) ? payload.backups : []
                win.currentGit = payload.git || win.currentGit
                win.showToast("Restored backup " + String(payload.restored || ""), false)
            } else if (opTag === "reload") {
                win.showToast("Reloaded successfully", false)
            } else if (opTag === "git-commit") {
                win.currentGit = payload.git || win.currentGit
                win.showToast("Committed " + String(payload.commit || "HEAD"), false)
                Engine.call("list", ["list"])
            } else if (opTag === "profile") {
                win.profileData = payload
            } else if (opTag === "updates") {
                win.updatesData = payload
            } else if (opTag === "pins" || opTag === "pin" || opTag === "unpin") {
                win.pinnedItems = Array.isArray(payload.resolved) ? payload.resolved : []
                var map = {}
                var rawPins = Array.isArray(payload.pins) ? payload.pins : []
                for (var i = 0; i < rawPins.length; i++) {
                    map[String(rawPins[i].configId) + "::" + String(rawPins[i].key)] = true
                }
                win.pinnedKeyMap = map
                if (opTag === "pin") win.showToast("Pinned to Omarchy Bar Quick Menu", false)
                if (opTag === "unpin") win.showToast("Unpinned from Bar Quick Menu", false)
            } else if (opTag === "discover") {
                win.discoveredCandidates = Array.isArray(payload.candidates) ? payload.candidates : []
                win.discoverLoaded = true
            } else if (opTag === "add") {
                win.showToast("Added config " + String(payload.id || ""), false)
                Engine.call("list", ["list"])
                if (payload.id) win.openConfig(String(payload.id), "", false)
            } else if (opTag === "bundles") {
                win.bundlesList = Array.isArray(payload.bundles) ? payload.bundles : []
            } else if (opTag === "validate-plan") {
                grokDrawer.validatedPlan = {
                    title: win._pendingPlanTitle || "Grok Optimization Plan",
                    changes: Array.isArray(payload.changes) ? payload.changes : []
                }
            } else if (opTag === "apply-plan") {
                win.showToast("Applied " + Number(payload.appliedCount || 0) + " change(s) as rollback bundle", false)
                win.refreshAll()
                if (win.activePage === "settings" && win.currentConfig) {
                    win.openConfig(String(win.currentConfig.id), win.highlightedKey, win.showAllRaw)
                }
            } else if (opTag === "rollback-bundle") {
                win.bundlesList = Array.isArray(payload.bundles) ? payload.bundles : []
                win.showToast("Rolled back bundle " + String(payload.bundleId || ""), false)
                win.refreshAll()
            } else if (opTag === "search") {
                win.searchResults = Array.isArray(payload.results) ? payload.results : []
            } else if (opTag === "ai-config-get" || opTag === "ai-config-set") {
                win.aiConfig = payload
                Grok.applyConfig(payload)
                if (opTag === "ai-config-set") {
                    Engine.call("ai-config-get", ["ai-config-get", "--include-secret"])
                    win.showToast("Saved Grok configuration", false)
                }
            } else if (opTag === "grok-context") {
                if (win._pendingGrokMode === "audit") {
                    Grok.runPerformanceAudit(payload)
                } else if (win._pendingGrokMode === "ask" && win._pendingGrokPrompt !== "") {
                    Grok.ask(win._pendingGrokPrompt, payload)
                }
                win._pendingGrokMode = ""
                win._pendingGrokPrompt = ""
            } else if (opTag === "grok-schema-prompt") {
                Grok.generateSchema(String(payload.prompt || ""), win._pendingSchemaTargetLabel)
            } else if (opTag === "install-schema") {
                win.showToast("Installed Grok controls for " + String(payload.id || "app"), false)
                Engine.call("list", ["list"])
                if (payload.id) win.openConfig(String(payload.id), "", false)
            }
        }
    }

    property string _pendingPlanTitle: ""

    Connections {
        target: Grok
        function onPlanExtracted(rawPlan) {
            win._pendingPlanTitle = String(rawPlan && rawPlan.title || "Grok Recommendations")
            Engine.call("validate-plan", ["validate-plan", "--json", Engine.toJsonString(rawPlan)])
        }
        function onSchemaGenerated(rawSchemaPayload) {
            Engine.call("install-schema", ["install-schema", "--json", Engine.toJsonString(rawSchemaPayload)])
        }
    }

    Connections {
        target: Runner
        function onFinishedSignal(exitCode, ok, label) {
            win.showToast(label + (ok ? " finished" : " failed (exit " + exitCode + ")"), !ok)
            Engine.call("updates", ["updates-overview"])
            Theme.reload()
        }
    }

    Component.onCompleted: {
        refreshAll()
        if (InitialRoute && Object.keys(InitialRoute).length > 0) {
            Qt.callLater(function() { handleDeepLink(InitialRoute) })
        }
    }

    // =========================================================================
    // MAIN 3-PANE DESKTOP SHELL
    // =========================================================================
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---------------------------------------------------------------------
        // LEFT SIDEBAR
        // ---------------------------------------------------------------------
        Rectangle {
            Layout.preferredWidth: 266
            Layout.fillHeight: true
            color: Theme.surface

            Rectangle {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: 1; color: Theme.border
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Brand Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Image {
                        width: 28; height: 28
                        source: "qrc:/qt/qml/Omadots/assets/brand/logo-mark.svg"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Omadots"; color: Theme.fg; font.pixelSize: 16; font.bold: true }
                        Text {
                            textFormat: Text.PlainText
                            text: "v" + AppVersion + " · " + Theme.themeName
                            color: Theme.fgMuted; font.pixelSize: 10; elide: Text.ElideRight; width: parent.width
                        }
                    }
                }

                // Global Command Palette Search Trigger
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 9
                    color: srchMa.containsMouse ? Theme.surfaceHover : Theme.bg
                    border.width: 1; border.color: Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 8
                        spacing: 8
                        Text { text: "\u{F0349}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                        Text { Layout.fillWidth: true; text: "Search everything…"; color: Theme.fgMuted; font.pixelSize: 12 }
                        Rectangle {
                            implicitWidth: kbdT.implicitWidth + 10; implicitHeight: 20; radius: 5
                            color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                            Text { id: kbdT; anchors.centerIn: parent; text: "Ctrl+K"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                        }
                    }
                    MouseArea {
                        id: srchMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { win.paletteInitialQuery = ""; win.paletteOpen = true }
                    }
                }

                // Core Navigation Links
                Column {
                    Layout.fillWidth: true
                    spacing: 3

                    Repeater {
                        model: [
                            { id: "overview", label: "Overview", icon: "\u{F056E}", badge: "" },
                            { id: "updates", label: "Updates & Services", icon: "\u{F06B0}", badge: (win.updatesData && win.updatesData.updatesAvailable) ? "NEW" : "" },
                            { id: "discover", label: "Discover Apps", icon: "\u{F0674}", badge: "" },
                            { id: "bundles", label: "Rollback Bundles", icon: "\u{F006F}", badge: win.bundlesList.length > 0 ? String(win.bundlesList.length) : "" }
                        ]

                        Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool active: win.activePage === modelData.id
                            width: parent.width; height: 34; radius: 8
                            color: active ? Theme.withAlpha(Theme.accent, 0.18) : (navMa.containsMouse ? Theme.surfaceHover : "transparent")
                            border.width: active ? 1 : 0; border.color: Theme.withAlpha(Theme.accent, 0.45)

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 9
                                Text {
                                    text: navItem.modelData.icon
                                    color: navItem.active ? Theme.accent : Theme.fgMuted
                                    font.family: Theme.monoFamily; font.pixelSize: 14
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: navItem.modelData.label
                                    color: navItem.active ? Theme.fg : Theme.fgMuted
                                    font.pixelSize: 13; font.bold: navItem.active
                                }
                                Rectangle {
                                    visible: navItem.modelData.badge !== ""
                                    implicitWidth: nbT.implicitWidth + 10; implicitHeight: 18; radius: 9
                                    color: navItem.modelData.badge === "NEW" ? Theme.accentSecondary : Theme.surfaceElevated
                                    Text {
                                        id: nbT; anchors.centerIn: parent
                                        text: navItem.modelData.badge
                                        color: navItem.modelData.badge === "NEW" ? Theme.bg : Theme.fgMuted
                                        font.family: Theme.monoFamily; font.pixelSize: 9; font.bold: true
                                    }
                                }
                            }
                            MouseArea {
                                id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.openPage(navItem.modelData.id)
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                // Categorized Omarchy Modules & Installed Apps
                ListView {
                    id: sideList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: win.categorizedSidebarRows()

                    delegate: Item {
                        id: sRow
                        required property var modelData
                        width: sideList.width
                        height: modelData.kind === "cat" ? 26 : 36

                        Text {
                            visible: sRow.modelData.kind === "cat"
                            anchors.left: parent.left; anchors.leftMargin: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                            textFormat: Text.PlainText
                            text: String(sRow.modelData.label || "").toUpperCase()
                            color: Theme.fgMuted
                            font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.7
                        }

                        Rectangle {
                            id: cfgItemRect
                            visible: sRow.modelData.kind === "cfg"
                            anchors.fill: parent
                            radius: 8
                            readonly property var c: sRow.modelData.cfg
                            readonly property bool selected: win.activePage === "settings" && win.currentConfig && c && win.currentConfig.id === c.id
                            readonly property color brand: Theme.parseColorOr(String(c && c.brandColor || ""), Theme.accent)
                            color: selected ? Theme.withAlpha(brand, 0.16) : (sMa.containsMouse ? Theme.surfaceHover : "transparent")
                            border.width: selected ? 1 : 0
                            border.color: Theme.withAlpha(brand, 0.45)

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8

                                AppBrandIcon {
                                    visible: Boolean(cfgItemRect.c)
                                    tileSize: 22
                                    iconSource: String(cfgItemRect.c && cfgItemRect.c.iconSource || "")
                                    iconGlyph: String(cfgItemRect.c && cfgItemRect.c.icon || "\u{F062E}")
                                    brandColor: cfgItemRect.brand
                                    dimmed: Boolean(cfgItemRect.c && !cfgItemRect.c.exists)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: String(cfgItemRect.c && cfgItemRect.c.name || "")
                                    color: cfgItemRect.selected ? Theme.fg : Theme.fgMuted
                                    font.pixelSize: 12
                                    font.bold: cfgItemRect.selected
                                }

                                Rectangle {
                                    visible: Boolean(cfgItemRect.c && cfgItemRect.c.git && cfgItemRect.c.git.dirty)
                                    width: 6; height: 6; radius: 3
                                    color: Theme.warning
                                }
                            }

                            MouseArea {
                                id: sMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: if (cfgItemRect.c) win.openConfig(String(cfgItemRect.c.id), "", false)
                            }
                        }
                    }
                }

                // Bottom Grok Toggle Pill
                Rectangle {
                    Layout.fillWidth: true
                    height: 38
                    radius: 10
                    color: win.grokOpen ? Theme.withAlpha(Theme.accentSecondary, 0.20) : Theme.surfaceElevated
                    border.width: 1
                    border.color: win.grokOpen ? Theme.accentSecondary : Theme.border

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                        Text { text: "\u{F0674}"; color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 15 }
                        Text { Layout.fillWidth: true; text: "Grok Assistant"; color: Theme.fg; font.pixelSize: 13; font.bold: true }
                        Text { text: "Ctrl+G"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.grokOpen = !win.grokOpen }
                }
            }
        }

        // ---------------------------------------------------------------------
        // CENTER WORKSPACE
        // ---------------------------------------------------------------------
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            OverviewView {
                anchors.fill: parent
                visible: win.activePage === "overview"
                profileData: win.profileData
                updatesData: win.updatesData
                pinnedItems: win.pinnedItems
                configs: win.configs
                busy: Engine.busy
                onOpenConfig: function(cid, key) { win.openConfig(cid, key, false) }
                onOpenPage: function(p) { win.openPage(p) }
                onOpenGrokAudit: win.triggerGrokAudit()
                onRunQuickUpdate: {
                    win.openPage("updates")
                    Runner.runCommand("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
                }
                onSetSetting: function(cid, k, v, t) {
                    Engine.call("set", ["set", "--id", cid, "--key", k, "--value", v, "--type", t])
                }
                onApplyLocalRec: function(rec) {
                    var plan = { title: rec.title || "Efficiency Fix", changes: rec.changes || [] }
                    Engine.call("apply-plan", ["apply-plan", "--source", "local", "--json", Engine.toJsonString(plan)])
                }
            }

            SettingsView {
                anchors.fill: parent
                visible: win.activePage === "settings"
                currentConfig: win.currentConfig
                sections: win.currentSections
                backups: win.currentBackups
                gitInfo: win.currentGit
                pinnedKeys: win.pinnedKeyMap
                highlightedKey: win.highlightedKey
                showAllRaw: win.showAllRaw
                busy: Engine.busy
                onSettingSaved: function(k, v, t, occ) {
                    if (!win.currentConfig) return
                    var argv = ["set", "--id", String(win.currentConfig.id), "--key", k, "--value", v, "--type", t, "--occurrence", String(occ)]
                    if (win.showAllRaw) argv.push("--all")
                    Engine.call("set", argv)
                }
                onReloadRequested: if (win.currentConfig) Engine.call("reload", ["reload", "--id", String(win.currentConfig.id)])
                onToggleRawRequested: if (win.currentConfig) win.openConfig(String(win.currentConfig.id), win.highlightedKey, !win.showAllRaw)
                onRestoreBackupRequested: function(bak) {
                    if (!win.currentConfig) return
                    var argv = ["restore", "--id", String(win.currentConfig.id)]
                    if (bak !== "") { argv.push("--backup"); argv.push(bak) }
                    if (win.showAllRaw) argv.push("--all")
                    Engine.call("restore", argv)
                }
                onGitCommitRequested: function(msg, scope) {
                    if (!win.currentConfig) return
                    Engine.call("git-commit", ["git-commit", "--id", String(win.currentConfig.id), "--message", msg, "--scope", scope])
                }
                onOpenRawFileRequested: function(path) { Engine.openRawFile(path) }
                onPinSettingRequested: function(cid, key, shouldPin) {
                    Engine.call(shouldPin ? "pin" : "unpin", [shouldPin ? "pin" : "unpin", "--id", cid, "--key", key])
                }
                onOptimizeWithGrokRequested: function(cid, cname) {
                    win.triggerGrokAsk("Review my settings in " + cname + " (" + cid + ") and recommend more efficient, responsive, or ergonomic values with an omadots-plan.")
                }
                onGenerateSchemaWithGrokRequested: function(cid, cname) {
                    win.triggerGrokSchemaForId(cid, cname)
                }
            }

            UpdatesView {
                anchors.fill: parent
                visible: win.activePage === "updates"
                updatesData: win.updatesData
                onRefreshRequested: Engine.call("updates", ["updates-overview"])
                onRunActionRequested: function(label, argv) { Runner.runCommand(label, argv) }
            }

            DiscoverView {
                anchors.fill: parent
                visible: win.activePage === "discover"
                candidates: win.discoveredCandidates
                loaded: win.discoverLoaded
                busy: Engine.busy
                onRefreshRequested: Engine.call("discover", ["discover"])
                onQuickAddRequested: function(p, n, fmt, rel) {
                    var argv = ["add", "--path", p, "--format", fmt || "auto"]
                    if (n !== "") { argv.push("--name"); argv.push(n) }
                    if (rel !== "") { argv.push("--reload"); argv.push(rel) }
                    Engine.call("add", argv)
                }
                onGrokCurateRequested: function(p, n) { win.triggerGrokSchemaForPath(p, n) }
            }

            BundlesView {
                anchors.fill: parent
                visible: win.activePage === "bundles"
                bundles: win.bundlesList
                busy: Engine.busy
                onRefreshRequested: Engine.call("bundles", ["bundles"])
                onRollbackBundleRequested: function(bid) { Engine.call("rollback-bundle", ["rollback-bundle", "--id", bid]) }
            }
        }

        // ---------------------------------------------------------------------
        // RIGHT GROK ASSISTANT PANEL
        // ---------------------------------------------------------------------
        GrokPanel {
            id: grokDrawer
            visible: win.grokOpen
            Layout.preferredWidth: 390
            Layout.fillHeight: true
            aiConfig: win.aiConfig
            activeContextLabel: (win.activePage === "settings" && win.currentConfig)
                ? String(win.currentConfig.name)
                : "All Omarchy & Installed Apps"
            onAskSubmitted: function(prompt) { win.triggerGrokAsk(prompt) }
            onAuditRequested: win.triggerGrokAudit()
            onApplyPlanRequested: function(title, changes) {
                var plan = { title: title, changes: changes }
                Engine.call("apply-plan", ["apply-plan", "--source", "grok", "--title", title, "--json", Engine.toJsonString(plan)])
            }
            onJumpToSetting: function(cid, key) { win.openConfig(cid, key, false) }
            onSaveAiConfigRequested: function(key, url, mdl) {
                var argv = ["ai-config-set", "--base-url", url, "--model", mdl]
                if (key !== "") { argv.push("--api-key"); argv.push(key) }
                Engine.call("ai-config-set", argv)
            }
            onCloseRequested: win.grokOpen = false
        }
    }

    // Global Command Palette Overlay (Ctrl+K)
    CommandPalette {
        open: win.paletteOpen
        query: win.paletteInitialQuery
        results: win.searchResults
        onSearchRequested: function(q) { Engine.call("search", ["search", "--query", q]) }
        onConfigSelected: function(cid, key) { win.openConfig(cid, key, false) }
        onActionTriggered: function(act) {
            win.openPage("updates")
            Runner.runCommand(String(act.title || "Action"), act.argv || [])
        }
        onAskGrokRequested: function(q) { win.triggerGrokAsk(q) }
        onClosed: win.paletteOpen = false
    }

    // Floating Toast Notification
    Rectangle {
        visible: win.toastVisible
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 20
        z: 100
        implicitWidth: Math.min(440, toastLbl.implicitWidth + 32)
        implicitHeight: toastLbl.implicitHeight + 18
        radius: 10
        color: win.toastError ? Theme.danger : Theme.surfaceElevated
        border.width: 1
        border.color: win.toastError ? Theme.danger : Theme.accent

        Text {
            id: toastLbl
            anchors.centerIn: parent
            width: Math.min(400, implicitWidth)
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            text: win.toastText
            color: win.toastError ? Theme.bg : Theme.fg
            font.pixelSize: 12
            font.bold: true
        }
    }
}
