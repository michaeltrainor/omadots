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
    property bool agentOpen: true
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

    // Pending Omarchy Agent actions waiting for context & resolved argv from Engine
    property string _pendingAgentMode: "" // "ask" | "audit" | "schema"
    property string _pendingAgentDisplay: ""
    property string _pendingAgentFullPrompt: ""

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
        Engine.call("agents-list", ["agents-list"])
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

    function triggerAgentAsk(promptText) {
        agentOpen = true
        _pendingAgentMode = "ask"
        _pendingAgentDisplay = String(promptText || "")
        var focusId = (activePage === "settings" && currentConfig) ? String(currentConfig.id) : ""
        Engine.call("agent-context", focusId ? ["agent-context", "--focus", focusId] : ["agent-context"])
    }

    function triggerAgentAudit() {
        agentOpen = true
        _pendingAgentMode = "audit"
        _pendingAgentDisplay = "Audit desktop performance & efficiency"
        var focusId = (activePage === "settings" && currentConfig) ? String(currentConfig.id) : ""
        Engine.call("agent-context", focusId ? ["agent-context", "--focus", focusId] : ["agent-context"])
    }

    function triggerAgentSchemaForPath(pathStr, labelStr) {
        agentOpen = true
        _pendingAgentMode = "schema"
        _pendingAgentDisplay = "Generate curated visual controls for " + (labelStr || pathStr)
        Engine.call("agent-schema-prompt", ["agent-schema-prompt", "--path", String(pathStr)])
    }

    function triggerAgentSchemaForId(cfgId, labelStr) {
        agentOpen = true
        _pendingAgentMode = "schema"
        _pendingAgentDisplay = "Generate curated visual controls for " + (labelStr || cfgId)
        Engine.call("agent-schema-prompt", ["agent-schema-prompt", "--id", String(cfgId)])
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
        if (route.openAgent || route.openGrok) {
            agentOpen = true
            var pr = String(route.agentPrompt || route.grokPrompt || "")
            if (pr !== "") {
                triggerAgentAsk(pr)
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
        onActivated: win.agentOpen = !win.agentOpen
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
                agentDrawer.validatedPlan = {
                    title: win._pendingPlanTitle || "Agent Optimization Plan",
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
            } else if (opTag === "agents-list" || opTag === "agent-select") {
                Agent.applyAgentInfo(payload)
                if (opTag === "agent-select") {
                    win.showToast("Active agent: " + String(payload.effectiveAgentName || "Auto"), false)
                }
            } else if (opTag === "agent-context") {
                if (payload.agents) Agent.applyAgentInfo(payload.agents)
                var fullPrompt = ""
                if (win._pendingAgentMode === "audit") {
                    fullPrompt = Agent.composeAuditPrompt(payload)
                } else if (win._pendingAgentMode === "ask") {
                    fullPrompt = Agent.composeChatPrompt(win._pendingAgentDisplay, payload)
                }
                if (fullPrompt !== "") {
                    win._pendingAgentFullPrompt = fullPrompt
                    Engine.call("agent-exec-spec", ["agent-exec-spec", "--agent", Agent.preferredAgent, "--prompt", fullPrompt])
                }
            } else if (opTag === "agent-schema-prompt") {
                win._pendingAgentFullPrompt = String(payload.prompt || "")
                Engine.call("agent-exec-spec", ["agent-exec-spec", "--agent", Agent.preferredAgent, "--prompt", win._pendingAgentFullPrompt])
            } else if (opTag === "agent-exec-spec") {
                var runMode = win._pendingAgentMode === "schema" ? "schema" : "chat"
                Agent.runResolved(runMode, win._pendingAgentDisplay, String(payload.agentName || Agent.activeAgentName), payload.headlessArgv || [])
                win._pendingAgentMode = ""
                win._pendingAgentDisplay = ""
                win._pendingAgentFullPrompt = ""
            } else if (opTag === "install-schema") {
                win.showToast("Installed curated controls for " + String(payload.id || "app"), false)
                Engine.call("list", ["list"])
                if (payload.id) win.openConfig(String(payload.id), "", false)
            }
        }
    }

    property string _pendingPlanTitle: ""

    Connections {
        target: Agent
        function onPlanExtracted(rawPlan) {
            win._pendingPlanTitle = String(rawPlan && rawPlan.title || "Agent Recommendations")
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

                // Bottom Omarchy Agent Toggle Pill
                Rectangle {
                    Layout.fillWidth: true
                    height: 38
                    radius: 10
                    color: win.agentOpen ? Theme.withAlpha(Theme.accentSecondary, 0.20) : Theme.surfaceElevated
                    border.width: 1
                    border.color: win.agentOpen ? Theme.accentSecondary : Theme.border

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                        Text { text: "\u{F0674}"; color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 15 }
                        Text { Layout.fillWidth: true; text: "Omarchy Agent"; color: Theme.fg; font.pixelSize: 13; font.bold: true }
                        Text { text: "Ctrl+G"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.agentOpen = !win.agentOpen }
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
                onOpenAgentAudit: win.triggerAgentAudit()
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
                onOptimizeWithAgentRequested: function(cid, cname) {
                    win.triggerAgentAsk("Review my settings in " + cname + " (" + cid + ") and recommend more efficient, responsive, or ergonomic values with an omadots-plan.")
                }
                onGenerateSchemaWithAgentRequested: function(cid, cname) {
                    win.triggerAgentSchemaForId(cid, cname)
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
                onAgentCurateRequested: function(p, n) { win.triggerAgentSchemaForPath(p, n) }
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
        // RIGHT OMARCHY AGENT ASSISTANT PANEL
        // ---------------------------------------------------------------------
        AgentPanel {
            id: agentDrawer
            visible: win.agentOpen
            Layout.preferredWidth: 390
            Layout.fillHeight: true
            activeContextLabel: (win.activePage === "settings" && win.currentConfig)
                ? String(win.currentConfig.name)
                : "All Omarchy & Installed Apps"
            onAskSubmitted: function(prompt) { win.triggerAgentAsk(prompt) }
            onAuditRequested: win.triggerAgentAudit()
            onApplyPlanRequested: function(title, changes) {
                var plan = { title: title, changes: changes }
                Engine.call("apply-plan", ["apply-plan", "--source", Agent.activeAgentId || "agent", "--title", title, "--json", Engine.toJsonString(plan)])
            }
            onJumpToSetting: function(cid, key) { win.openConfig(cid, key, false) }
            onSelectAgentRequested: function(aid) {
                Engine.call("agent-select", ["agent-select", "--agent", aid])
            }
            onRefreshAgentsRequested: Engine.call("agents-list", ["agents-list"])
            onOpenTerminalRequested: function(prompt) { Agent.openInTerminal(prompt) }
            onCloseRequested: win.agentOpen = false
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
        onAskAgentRequested: function(q) { win.triggerAgentAsk(q) }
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
