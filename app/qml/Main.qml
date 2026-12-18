import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import "views"

ApplicationWindow {
    id: win

    visible: true
    width: 1180
    height: 780
    minimumWidth: 880
    minimumHeight: 580
    title: "Omadots"
    color: Theme.bg

    // Clean 2-pane default layout; Agent Drawer opens on demand (Ctrl+G or any task trigger)
    property string activePage: "overview" // "overview" | "settings" | "updates" | "discover" | "bundles"
    property bool agentOpen: false
    property bool paletteOpen: false
    property string paletteInitialQuery: ""

    // Engine-backed state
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
    property var goalPresets: []

    property string _pendingTaskMode: ""
    property string _pendingDisplayLabel: ""
    property string _pendingPlanTitle: ""
    property int lastEstimatedTokens: 0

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

    function activePageTitle() {
        if (activePage === "settings") return currentConfig ? String(currentConfig.name || "Settings") : "Loading…"
        if (activePage === "updates") return "Updates & Maintenance"
        if (activePage === "discover") return "Discover Apps"
        if (activePage === "bundles") return "Rollback Bundles"
        return "Overview"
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
        Engine.call("prompt-tasks", ["prompt-tasks"])
        Engine.call("agents-list", ["agents-list"])
        Engine.call("bundles", ["bundles"])
        Engine.call("pins", ["pins"])
        Engine.call("profile", ["profile"])
        Engine.call("updates", ["updates-overview"])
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

    // Direct Prompt Library Task Dispatchers (single fast Engine round-trip!)
    function runPromptTask(taskName, displayLabel, extraArgs, modeOverride) {
        agentOpen = true
        _pendingTaskMode = modeOverride || (taskName === "author_schema" ? "schema" : "chat")
        _pendingDisplayLabel = displayLabel
        var argv = ["prompt-build", "--task", taskName, "--agent", Agent.preferredAgent, "--resolve-agent"]
        if (((extraArgs) && typeof (extraArgs).length === "number" && typeof (extraArgs) !== "string")) argv = argv.concat(extraArgs)
        Engine.call("prompt-build", argv)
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
            if (pr !== "") runPromptTask("locate_setting", pr, ["--query", pr], "chat")
        }
        if (route.runUpdate) {
            openPage("updates")
            Runner.runCommand("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
        }
    }

    Shortcut { sequences: ["Ctrl+K", "Ctrl+P"]; onActivated: { win.paletteInitialQuery = ""; win.paletteOpen = !win.paletteOpen } }
    Shortcut { sequence: "Ctrl+G"; onActivated: win.agentOpen = !win.agentOpen }
    Shortcut { sequence: "Ctrl+R"; onActivated: win.refreshAll() }

    Timer { id: toastTimer; interval: 3200; repeat: false; onTriggered: win.toastVisible = false }

    Connections {
        target: Engine
        function onResponseReceived(reqId, opTag, payload) {
            if (!payload || !payload.ok) {
                var err = (payload && payload.error) ? String(payload.error) : (opTag + " failed")
                win.showToast(err, true)
                return
            }

            if (opTag === "list") {
                win.configs = ((payload.configs) && typeof (payload.configs).length === "number" && typeof (payload.configs) !== "string") ? payload.configs : []
            } else if (opTag === "inspect") {
                win.currentConfig = payload.config || null
                win.currentSections = ((payload.sections) && typeof (payload.sections).length === "number" && typeof (payload.sections) !== "string") ? payload.sections : []
                win.currentBackups = ((payload.backups) && typeof (payload.backups).length === "number" && typeof (payload.backups) !== "string") ? payload.backups : []
                win.currentGit = payload.git || ({ tracked: false })
                win.showAllRaw = Boolean(payload.config && payload.config.showingAll)
            } else if (opTag === "set") {
                if (win.activePage === "settings" && payload.config && win.currentConfig && payload.config.id === win.currentConfig.id) {
                    win.currentConfig = payload.config
                    win.currentSections = ((payload.sections) && typeof (payload.sections).length === "number" && typeof (payload.sections) !== "string") ? payload.sections : []
                    win.currentBackups = ((payload.backups) && typeof (payload.backups).length === "number" && typeof (payload.backups) !== "string") ? payload.backups : []
                    win.currentGit = payload.git || ({ tracked: false })
                }
                win.showToast("Saved " + String(payload.savedKey || "setting"), false)
                Engine.call("pins", ["pins"])
                Engine.call("profile", ["profile"])
                if (payload.config && payload.config.id === "omarchy-appearance") Theme.reload()
            } else if (opTag === "restore") {
                win.currentConfig = payload.config || win.currentConfig
                win.currentSections = ((payload.sections) && typeof (payload.sections).length === "number" && typeof (payload.sections) !== "string") ? payload.sections : []
                win.currentBackups = ((payload.backups) && typeof (payload.backups).length === "number" && typeof (payload.backups) !== "string") ? payload.backups : []
                win.currentGit = payload.git || win.currentGit
                win.showToast("Restored " + String(payload.restored || ""), false)
            } else if (opTag === "reload") {
                win.showToast("Reloaded", false)
            } else if (opTag === "git-commit") {
                win.currentGit = payload.git || win.currentGit
                win.showToast("Committed " + String(payload.commit || "HEAD"), false)
                Engine.call("list", ["list"])
            } else if (opTag === "profile") {
                win.profileData = payload
            } else if (opTag === "updates") {
                win.updatesData = payload
            } else if (opTag === "pins" || opTag === "pin" || opTag === "unpin") {
                win.pinnedItems = ((payload.resolved) && typeof (payload.resolved).length === "number" && typeof (payload.resolved) !== "string") ? payload.resolved : []
                var map = {}
                var rawPins = ((payload.pins) && typeof (payload.pins).length === "number" && typeof (payload.pins) !== "string") ? payload.pins : []
                for (var i = 0; i < rawPins.length; i++) map[String(rawPins[i].configId) + "::" + String(rawPins[i].key)] = true
                win.pinnedKeyMap = map
                if (opTag === "pin") win.showToast("Pinned to Bar Quick Menu", false)
                if (opTag === "unpin") win.showToast("Unpinned from Bar Quick Menu", false)
            } else if (opTag === "discover") {
                win.discoveredCandidates = ((payload.candidates) && typeof (payload.candidates).length === "number" && typeof (payload.candidates) !== "string") ? payload.candidates : []
                win.discoverLoaded = true
            } else if (opTag === "add") {
                win.showToast("Added " + String(payload.id || ""), false)
                Engine.call("list", ["list"])
                if (payload.id) win.openConfig(String(payload.id), "", false)
            } else if (opTag === "bundles") {
                win.bundlesList = ((payload.bundles) && typeof (payload.bundles).length === "number" && typeof (payload.bundles) !== "string") ? payload.bundles : []
            } else if (opTag === "validate-plan") {
                agentDrawer.validatedPlan = {
                    title: win._pendingPlanTitle || "Optimization Plan",
                    changes: ((payload.changes) && typeof (payload.changes).length === "number" && typeof (payload.changes) !== "string") ? payload.changes : []
                }
            } else if (opTag === "apply-plan") {
                win.showToast("Applied " + Number(payload.appliedCount || 0) + " change(s) as rollback bundle", false)
                win.refreshAll()
                if (win.activePage === "settings" && win.currentConfig) {
                    win.openConfig(String(win.currentConfig.id), win.highlightedKey, win.showAllRaw)
                }
            } else if (opTag === "rollback-bundle") {
                win.bundlesList = ((payload.bundles) && typeof (payload.bundles).length === "number" && typeof (payload.bundles) !== "string") ? payload.bundles : []
                win.showToast("Rolled back bundle", false)
                win.refreshAll()
            } else if (opTag === "search") {
                win.searchResults = ((payload.results) && typeof (payload.results).length === "number" && typeof (payload.results) !== "string") ? payload.results : []
            } else if (opTag === "agents-list" || opTag === "agent-select") {
                Agent.applyAgentInfo(payload)
                if (opTag === "agent-select") win.showToast("Agent: " + String(payload.effectiveAgentName || "Auto"), false)
            } else if (opTag === "prompt-tasks") {
                win.goalPresets = ((payload.goals) && typeof (payload.goals).length === "number" && typeof (payload.goals) !== "string") ? payload.goals : []
            } else if (opTag === "prompt-build") {
                win.lastEstimatedTokens = Number(payload.estimatedTokens || 0)
                Agent.runResolved(
                    win._pendingTaskMode || "chat",
                    win._pendingDisplayLabel || String(payload.title || "Task"),
                    String(payload.agentName || Agent.activeAgentName),
                    payload.headlessArgv || [],
                    String(payload.contextPreview || "")
                )
            } else if (opTag === "install-schema") {
                win.showToast("Installed controls for " + String(payload.id || "app"), false)
                Engine.call("list", ["list"])
                if (payload.id) win.openConfig(String(payload.id), "", false)
            }
        }
    }

    Connections {
        target: Agent
        function onPlanExtracted(rawPlan) {
            win._pendingPlanTitle = String(rawPlan && rawPlan.title || "Agent Plan")
            Engine.call("validate-plan", ["validate-plan", "--json", Engine.toJsonString(rawPlan)])
        }
        function onSchemaGenerated(rawSchemaPayload) {
            Engine.call("install-schema", ["install-schema", "--json", Engine.toJsonString(rawSchemaPayload)])
        }
    }

    Connections {
        target: Runner
        function onFinishedSignal(exitCode, ok, label) {
            win.showToast(label + (ok ? " completed" : " failed (exit " + exitCode + ")"), !ok)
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
    // CLEAN 2-PANE SHELL (+ ON-DEMAND AGENT DRAWER)
    // =========================================================================
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // LEFT NAVIGATION RAIL (Omarchy dark_background + 1px hairline)
        Rectangle {
            Layout.preferredWidth: 236
            Layout.fillHeight: true
            color: Theme.darkBg

            Rectangle {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: 1; color: Theme.border
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.rightMargin: 1
                spacing: 0

                // Minimal 44px Title Cell
                Rectangle {
                    Layout.fillWidth: true; height: 44
                    color: Theme.darkBg
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 8
                        Text { text: "\u{F062E}"; color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 15 }
                        Text { text: "OMADOTS"; color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 13; font.bold: true; font.letterSpacing: 1.0 }
                        Item { Layout.fillWidth: true }
                        Text { text: Theme.themeName; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; elide: Text.ElideRight; Layout.maximumWidth: 90 }
                    }
                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.border }
                }

                // Core Sections
                Column {
                    Layout.fillWidth: true
                    topPadding: 8; bottomPadding: 8
                    spacing: 1

                    Repeater {
                        model: [
                            { id: "overview", label: "Overview", icon: "\u{F056E}", badge: "" },
                            { id: "updates", label: "Updates", icon: "\u{F06B0}", badge: (win.updatesData && win.updatesData.updatesAvailable) ? "!" : "" },
                            { id: "discover", label: "Discover", icon: "\u{F0349}", badge: "" },
                            { id: "bundles", label: "Bundles", icon: "\u{F006F}", badge: win.bundlesList.length > 0 ? String(win.bundlesList.length) : "" }
                        ]

                        Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool active: win.activePage === modelData.id
                            width: parent.width; height: 30
                            color: active ? Theme.selection : (navMa.containsMouse ? Theme.lighterBg : "transparent")

                            Rectangle {
                                visible: navItem.active
                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                width: 2; color: Theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 9
                                Text { text: navItem.modelData.icon; color: navItem.active ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 13 }
                                Text { Layout.fillWidth: true; text: navItem.modelData.label; color: navItem.active ? Theme.fgBright : Theme.fgSecondary; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: navItem.active }
                                Text { visible: navItem.modelData.badge !== ""; text: navItem.modelData.badge; color: navItem.modelData.badge === "!" ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true }
                            }
                            MouseArea { id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.openPage(navItem.modelData.id) }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                // Categorized Omarchy Modules & Apps List
                ListView {
                    id: sideList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    topMargin: 6; bottomMargin: 12
                    clip: true
                    spacing: 1
                    model: win.categorizedSidebarRows()

                    delegate: Item {
                        id: sRow
                        required property var modelData
                        width: sideList.width
                        height: modelData.kind === "cat" ? 26 : 30

                        Text {
                            visible: sRow.modelData.kind === "cat"
                            anchors.left: parent.left; anchors.leftMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                            textFormat: Text.PlainText
                            text: String(sRow.modelData.label || "").toUpperCase()
                            color: Theme.fgMuted
                            font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8
                        }

                        Rectangle {
                            id: cfgItemRect
                            visible: sRow.modelData.kind === "cfg"
                            anchors.fill: parent
                            readonly property var c: sRow.modelData.cfg
                            readonly property bool selected: Boolean(win.activePage === "settings" && win.currentConfig && c && win.currentConfig.id === c.id)
                            color: selected ? Theme.selection : (sMa.containsMouse ? Theme.lighterBg : "transparent")

                            Rectangle {
                                visible: cfgItemRect.selected
                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                width: 2; color: Theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 8
                                Text {
                                    text: String(cfgItemRect.c && cfgItemRect.c.icon || "\u{F062E}")
                                    color: cfgItemRect.selected ? Theme.accent : Theme.fgMuted
                                    font.family: Theme.monoFamily; font.pixelSize: 12
                                }
                                Text {
                                    Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                                    text: String(cfgItemRect.c && cfgItemRect.c.name || "")
                                    color: cfgItemRect.selected ? Theme.fgBright : Theme.fgSecondary
                                    font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: cfgItemRect.selected
                                }
                                Rectangle {
                                    visible: Boolean(cfgItemRect.c && cfgItemRect.c.git && cfgItemRect.c.git.dirty)
                                    width: 5; height: 5; radius: 2.5; color: Theme.warning
                                }
                            }

                            MouseArea {
                                id: sMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: if (cfgItemRect.c) win.openConfig(String(cfgItemRect.c.id), "", false)
                            }
                        }
                    }
                }
            }
        }

        // CENTER WORKSPACE (Top 44px Command Bar + Active View)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top Command Bar
            Rectangle {
                Layout.fillWidth: true
                height: 44
                color: Theme.bg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20; anchors.rightMargin: 14
                    spacing: 12

                    Text {
                        textFormat: Text.PlainText
                        text: win.activePageTitle()
                        color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    // Compact Ctrl+K Search Trigger
                    Rectangle {
                        implicitWidth: 220; implicitHeight: 28; radius: Theme.radiusSm
                        color: srchMa.containsMouse ? Theme.lighterBg : Theme.darkBg
                        border.width: 1; border.color: Theme.border
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                            Text { text: "\u{F0349}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 12 }
                            Text { Layout.fillWidth: true; text: "Search settings…"; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11 }
                            Text { text: "Ctrl+K"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                        }
                        MouseArea { id: srchMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.paletteInitialQuery = ""; win.paletteOpen = true } }
                    }

                    // On-demand Agent Toggle
                    Rectangle {
                        implicitWidth: agTogRow.implicitWidth + 16; implicitHeight: 28; radius: Theme.radiusSm
                        color: win.agentOpen ? Theme.accent : (agTogMa.containsMouse ? Theme.lighterBg : Theme.darkBg)
                        border.width: 1; border.color: win.agentOpen ? Theme.accent : Theme.border
                        Row {
                            id: agTogRow; anchors.centerIn: parent; spacing: 6
                            Text { text: "\u{F0674}"; color: win.agentOpen ? Theme.onAccent : Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 12 }
                            Text { text: Agent.activeAgentName; color: win.agentOpen ? Theme.onAccent : Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: win.agentOpen }
                        }
                        MouseArea { id: agTogMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.agentOpen = !win.agentOpen }
                    }
                }

                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.border }
            }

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
                    onOpenAgentAudit: win.runPromptTask("audit_performance", "System Performance Audit", [], "chat")
                    onRunQuickUpdate: {
                        win.openPage("updates")
                        Runner.runCommand("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
                    }
                    onSetSetting: function(cid, k, v, t) { Engine.call("set", ["set", "--id", cid, "--key", k, "--value", v, "--type", t]) }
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
                    onPinSettingRequested: function(cid, key, shouldPin) { Engine.call(shouldPin ? "pin" : "unpin", [shouldPin ? "pin" : "unpin", "--id", cid, "--key", key]) }
                    onTuneModuleRequested: function(cid, cname) { win.runPromptTask("tune_module", "Tune " + cname, ["--id", cid], "chat") }
                    onExplainSettingRequested: function(cid, key, lbl) { win.runPromptTask("explain_setting", "Explain " + lbl, ["--id", cid, "--key", key], "chat") }
                    onGenerateSchemaRequested: function(cid, cname) { win.runPromptTask("author_schema", "Curate controls for " + cname, ["--id", cid], "schema") }
                }

                UpdatesView {
                    anchors.fill: parent
                    visible: win.activePage === "updates"
                    updatesData: win.updatesData
                    onRefreshRequested: Engine.call("updates", ["updates-overview"])
                    onRunActionRequested: function(label, argv) { Runner.runCommand(label, argv) }
                    onDiagnoseLogRequested: function(logText) { win.runPromptTask("diagnose_command", "Diagnose command error", ["--log", logText], "chat") }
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
                    onAgentCurateRequested: function(p, n) { win.runPromptTask("author_schema", "Curate controls for " + (n || p), ["--path", p], "schema") }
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
        }

        // ON-DEMAND RIGHT AGENT PANEL
        AgentPanel {
            id: agentDrawer
            visible: win.agentOpen
            Layout.preferredWidth: 360
            Layout.fillHeight: true
            goalPresets: win.goalPresets
            lastEstimatedTokens: win.lastEstimatedTokens
            activeContextLabel: (win.activePage === "settings" && win.currentConfig)
                ? String(win.currentConfig.name)
                : "All Omarchy & Installed Apps"
            onLocateSubmitted: function(q) {
                var extra = ["--query", q]
                if (win.activePage === "settings" && win.currentConfig) extra = extra.concat(["--id", String(win.currentConfig.id)])
                win.runPromptTask("locate_setting", q, extra, "chat")
            }
            onAuditRequested: win.runPromptTask("audit_performance", "System Performance Audit", [], "chat")
            onGoalPresetRequested: function(gid, glabel) { win.runPromptTask("apply_goal", "Goal: " + glabel, ["--goal", gid], "chat") }
            onApplyPlanRequested: function(title, changes) {
                var plan = { title: title, changes: changes }
                Engine.call("apply-plan", ["apply-plan", "--source", Agent.activeAgentId || "agent", "--title", title, "--json", Engine.toJsonString(plan)])
            }
            onJumpToSetting: function(cid, key) { win.openConfig(cid, key, false) }
            onSelectAgentRequested: function(aid) { Engine.call("agent-select", ["agent-select", "--agent", aid]) }
            onRefreshAgentsRequested: Engine.call("agents-list", ["agents-list"])
            onOpenTerminalRequested: function(prompt) { Agent.openInTerminal(prompt) }
            onCloseRequested: win.agentOpen = false
        }
    }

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
        onAskAgentRequested: function(q) { win.runPromptTask("locate_setting", q, ["--query", q], "chat") }
        onClosed: win.paletteOpen = false
    }

    // Minimal Toast Bar
    Rectangle {
        visible: win.toastVisible
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 16
        z: 100
        implicitWidth: Math.min(420, toastLbl.implicitWidth + 26)
        implicitHeight: toastLbl.implicitHeight + 14
        radius: Theme.radiusSm
        color: win.toastError ? Theme.danger : Theme.darkBg
        border.width: 1; border.color: win.toastError ? Theme.danger : Theme.accent
        Text {
            id: toastLbl; anchors.centerIn: parent
            width: Math.min(394, implicitWidth)
            textFormat: Text.PlainText; wrapMode: Text.WordWrap
            text: win.toastText
            color: win.toastError ? Theme.darkerBg : Theme.fgBright
            font.family: Theme.fontFamily; font.pixelSize: 12
        }
    }
}
