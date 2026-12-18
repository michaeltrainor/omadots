import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root

    property var currentConfig: null
    property var sections: []
    property var backups: []
    property var gitInfo: ({ tracked: false })
    property var pinnedKeys: ({})
    property string highlightedKey: ""
    property bool showAllRaw: false
    property bool busy: false

    property string filterQuery: ""
    property bool backupsDrawerOpen: false
    property bool gitDrawerOpen: false
    property bool addKeyDrawerOpen: false
    property bool commitAllArmed: false

    signal settingSaved(string key, string valueStr, string valueType, int occurrence)
    signal reloadRequested()
    signal toggleRawRequested()
    signal restoreBackupRequested(string backupName)
    signal gitCommitRequested(string message, string scope)
    signal openRawFileRequested(string path)
    signal pinSettingRequested(string configId, string key, bool shouldPin)
    signal tuneModuleRequested(string configId, string configName)
    signal explainSettingRequested(string configId, string key, string label)
    signal generateSchemaRequested(string configId, string configName)

    readonly property bool isSysMod: Boolean(currentConfig && currentConfig.isSystemModule)

    onCurrentConfigChanged: {
        filterQuery = ""
        backupsDrawerOpen = false
        gitDrawerOpen = false
        addKeyDrawerOpen = false
        commitAllArmed = false
    }

    function filteredSections() {
        var q = filterQuery.trim().toLowerCase()
        var out = []
        var secs = sections || []
        for (var s = 0; s < secs.length; s++) {
            var sec = secs[s]
            var matched = []
            var items = (sec && ((sec.items) && typeof (sec.items).length === "number" && typeof (sec.items) !== "string")) ? sec.items : []
            for (var i = 0; i < items.length; i++) {
                var it = items[i]
                if (!q) matched.push(it)
                else {
                    var hay = (String(it.label || "") + " " + String(it.key || "") + " " + String(it.description || "") + " " + String(it.value || "")).toLowerCase()
                    if (hay.indexOf(q) !== -1) matched.push(it)
                }
            }
            if (matched.length > 0) out.push({ name: sec.name, items: matched })
        }
        return out
    }

    spacing: 0

    // Main Scrollable Settings Workspace
    ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        Column {
            width: Math.min(parent.width - 56, 860)
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22
            spacing: 16
            bottomPadding: 40

            // Clean Module Header Strip
            RowLayout {
                width: parent.width
                spacing: 12

                AppBrandIcon {
                    tileSize: 34
                    active: true
                    iconSource: root.isSysMod ? "" : String(root.currentConfig && root.currentConfig.iconSource || "")
                    iconGlyph: String(root.currentConfig && root.currentConfig.icon || "\u{F062E}")
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Row {
                        spacing: 8
                        Text {
                            textFormat: Text.PlainText
                            text: String(root.currentConfig && root.currentConfig.name || "")
                            color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 17; font.bold: true
                        }
                        Text {
                            visible: Boolean(root.currentConfig)
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.PlainText
                            text: root.isSysMod ? "[OMARCHY]" : ("[" + String(root.currentConfig && (root.currentConfig.detectedFormat || root.currentConfig.format) || "AUTO").toUpperCase() + "]")
                            color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10
                        }
                    }
                    Text {
                        width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                        text: String(root.currentConfig && root.currentConfig.displayPath || "") +
                              (root.currentConfig && !root.currentConfig.exists && !root.isSysMod ? "  (created on first edit)" : "")
                        color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                    }
                }

                // Direct Prompt Library trigger: tune_module
                Rectangle {
                    implicitWidth: tuneRow.implicitWidth + 16; implicitHeight: 28; radius: Theme.radiusSm
                    color: Theme.accent
                    Row {
                        id: tuneRow; anchors.centerIn: parent; spacing: 5
                        Text { text: "\u{F0674}"; color: Theme.onAccent; font.family: Theme.monoFamily; font.pixelSize: 12 }
                        Text { text: "Tune"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.currentConfig) root.tuneModuleRequested(root.currentConfig.id, root.currentConfig.name)
                    }
                }

                Rectangle {
                    visible: Boolean(root.currentConfig && root.currentConfig.reload)
                    width: 28; height: 28; radius: Theme.radiusSm
                    color: relMa.containsMouse ? Theme.lighterBg : Theme.darkBg
                    border.width: 1; border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "\u{F0450}"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: relMa.containsMouse; ToolTip.text: "Reload: " + String(root.currentConfig && root.currentConfig.reload || "")
                    MouseArea { id: relMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.reloadRequested() }
                }

                Rectangle {
                    visible: !root.isSysMod
                    width: 28; height: 28; radius: Theme.radiusSm
                    color: root.backupsDrawerOpen ? Theme.selection : (bakMa.containsMouse ? Theme.lighterBg : Theme.darkBg)
                    border.width: 1; border.color: root.backupsDrawerOpen ? Theme.accent : Theme.border
                    Text { anchors.centerIn: parent; text: "\u{F006F}"; color: root.backups.length > 0 ? Theme.fg : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: bakMa.containsMouse; ToolTip.text: "Backups (" + root.backups.length + ")"
                    MouseArea {
                        id: bakMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.backupsDrawerOpen = !root.backupsDrawerOpen; if (root.backupsDrawerOpen) { root.gitDrawerOpen = false; root.addKeyDrawerOpen = false } }
                    }
                }

                Rectangle {
                    visible: !root.isSysMod
                    width: 28; height: 28; radius: Theme.radiusSm
                    color: root.gitDrawerOpen ? Theme.selection : (gitMa.containsMouse ? Theme.lighterBg : Theme.darkBg)
                    border.width: 1; border.color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : (root.gitDrawerOpen ? Theme.accent : Theme.border)
                    Text {
                        anchors.centerIn: parent; text: "\u{F062C}"
                        color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : (root.gitInfo && root.gitInfo.tracked ? Theme.accent : Theme.fgMuted)
                        font.family: Theme.monoFamily; font.pixelSize: 13
                    }
                    ToolTip.visible: gitMa.containsMouse; ToolTip.text: "Git status & commit"
                    MouseArea {
                        id: gitMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.gitDrawerOpen = !root.gitDrawerOpen; if (root.gitDrawerOpen) { root.backupsDrawerOpen = false; root.addKeyDrawerOpen = false } }
                    }
                }

                Rectangle {
                    visible: !root.isSysMod
                    width: 28; height: 28; radius: Theme.radiusSm
                    color: rawOpenMa.containsMouse ? Theme.lighterBg : Theme.darkBg
                    border.width: 1; border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "\u{F03CC}"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: rawOpenMa.containsMouse; ToolTip.text: "Open raw file in editor"
                    MouseArea { id: rawOpenMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.currentConfig) root.openRawFileRequested(root.currentConfig.path) }
                }
            }

            // Filter + Raw Mode + Add Key Row
            RowLayout {
                width: parent.width
                spacing: 6

                TextField {
                    id: localSearch
                    Layout.fillWidth: true; implicitHeight: 30
                    placeholderText: "Filter settings…"
                    placeholderTextColor: Theme.fgMuted
                    text: root.filterQuery
                    color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12
                    onTextEdited: root.filterQuery = text
                    background: Rectangle {
                        radius: Theme.radiusSm; color: Theme.darkerBg
                        border.width: 1; border.color: localSearch.activeFocus ? Theme.accent : Theme.border
                    }
                }

                Rectangle {
                    visible: !root.isSysMod && Boolean(root.currentConfig && root.currentConfig.curatedOnly && (root.showAllRaw || Number(root.currentConfig.hiddenRawCount || 0) > 0))
                    implicitWidth: rawModeTxt.implicitWidth + 16; implicitHeight: 30; radius: Theme.radiusSm
                    color: root.showAllRaw ? Theme.selection : Theme.darkBg
                    border.width: 1; border.color: root.showAllRaw ? Theme.accent : Theme.border
                    Text {
                        id: rawModeTxt; anchors.centerIn: parent; textFormat: Text.PlainText
                        text: root.showAllRaw ? "Curated" : ("+" + Number(root.currentConfig && root.currentConfig.hiddenRawCount || 0) + " raw")
                        color: root.showAllRaw ? Theme.accent : Theme.fgSecondary
                        font.family: Theme.monoFamily; font.pixelSize: 11
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleRawRequested() }
                }

                Rectangle {
                    visible: !root.isSysMod && Boolean(root.currentConfig && !root.currentConfig.isPreset)
                    implicitWidth: gSchTxt.implicitWidth + 16; implicitHeight: 30; radius: Theme.radiusSm
                    color: Theme.darkBg; border.width: 1; border.color: Theme.border
                    Text { id: gSchTxt; anchors.centerIn: parent; text: "Curate Controls"; color: Theme.accent; font.family: Theme.fontFamily; font.pixelSize: 11 }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.currentConfig) root.generateSchemaRequested(root.currentConfig.id, root.currentConfig.name)
                    }
                }

                Rectangle {
                    visible: !root.isSysMod
                    implicitWidth: addKTxt.implicitWidth + 16; implicitHeight: 30; radius: Theme.radiusSm
                    color: root.addKeyDrawerOpen ? Theme.selection : Theme.darkBg
                    border.width: 1; border.color: root.addKeyDrawerOpen ? Theme.accent : Theme.border
                    Text { id: addKTxt; anchors.centerIn: parent; text: "+ Key"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 11 }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.addKeyDrawerOpen = !root.addKeyDrawerOpen; if (root.addKeyDrawerOpen) { root.backupsDrawerOpen = false; root.gitDrawerOpen = false } }
                    }
                }
            }

            // Inline Backups Drawer
            Rectangle {
                visible: root.backupsDrawerOpen
                width: parent.width; implicitHeight: bakCol.implicitHeight + 20
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.borderStrong

                Column {
                    id: bakCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    spacing: 6
                    RowLayout {
                        width: parent.width
                        Text { Layout.fillWidth: true; text: "AUTOMATIC BACKUPS (" + root.backups.length + ")"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true }
                        Rectangle {
                            visible: root.backups.length > 0
                            implicitWidth: revT.implicitWidth + 14; implicitHeight: 24; radius: Theme.radiusSm
                            color: Theme.accent
                            Text { id: revT; anchors.centerIn: parent; text: "Revert Latest"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.restoreBackupRequested("") }
                        }
                    }
                    Text {
                        visible: root.backups.length === 0
                        text: "Snapshots are written automatically before every file edit."
                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                    }
                    Repeater {
                        model: root.backups.slice(0, 8)
                        RowLayout {
                            required property var modelData
                            width: bakCol.width; spacing: 8
                            Text {
                                Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                                text: String(modelData.name || "") + "  (" + String(modelData.size || 0) + " B)"
                                color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                            }
                            Text {
                                text: "Restore"; color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.restoreBackupRequested(String(modelData.name || "")) }
                            }
                        }
                    }
                }
            }

            // Inline Git Drawer
            Rectangle {
                visible: root.gitDrawerOpen
                width: parent.width; implicitHeight: gitCol.implicitHeight + 20
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.borderStrong

                Column {
                    id: gitCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    spacing: 6
                    Text {
                        visible: !(root.gitInfo && root.gitInfo.tracked)
                        text: "Not tracked in a Git repository."
                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                    }
                    Column {
                        visible: Boolean(root.gitInfo && root.gitInfo.tracked)
                        width: parent.width; spacing: 6
                        Text {
                            textFormat: Text.PlainText
                            text: String(root.gitInfo && root.gitInfo.branch || "HEAD") + "  ·  " + String(root.gitInfo && root.gitInfo.displayRepoRoot || "") +
                                  "  ·  " + ((root.gitInfo && root.gitInfo.dirty) ? (Number(root.gitInfo.changedCount || 0) + " modified") : "clean")
                            color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : Theme.success
                            font.family: Theme.monoFamily; font.pixelSize: 11
                        }
                        RowLayout {
                            visible: Boolean(root.gitInfo && root.gitInfo.dirty)
                            width: parent.width; spacing: 6
                            TextField {
                                id: gitMsgInput; Layout.fillWidth: true; implicitHeight: 28
                                placeholderText: "Commit message…"
                                placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12
                                background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: Theme.border }
                            }
                            Rectangle {
                                visible: Boolean(root.gitInfo && root.gitInfo.fileDirty)
                                implicitWidth: cfT.implicitWidth + 14; implicitHeight: 28; radius: Theme.radiusSm
                                color: Theme.accent
                                Text { id: cfT; anchors.centerIn: parent; text: "Commit File"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var m = gitMsgInput.text.trim() || ("Update " + String(root.currentConfig.name))
                                        root.gitCommitRequested(m, "file"); gitMsgInput.text = ""
                                    }
                                }
                            }
                            Rectangle {
                                implicitWidth: caT.implicitWidth + 14; implicitHeight: 28; radius: Theme.radiusSm
                                color: root.commitAllArmed ? Theme.danger : Theme.lighterBg
                                border.width: 1; border.color: root.commitAllArmed ? Theme.danger : Theme.border
                                Text {
                                    id: caT; anchors.centerIn: parent
                                    text: root.commitAllArmed ? "Confirm All" : "Commit Repo"
                                    color: root.commitAllArmed ? Theme.darkerBg : Theme.fg
                                    font.family: Theme.fontFamily; font.pixelSize: 11
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!root.commitAllArmed) root.commitAllArmed = true
                                        else {
                                            var m = gitMsgInput.text.trim() || ("Update " + String(root.currentConfig.name))
                                            root.gitCommitRequested(m, "all"); gitMsgInput.text = ""; root.commitAllArmed = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Inline Add Key Drawer
            Rectangle {
                visible: root.addKeyDrawerOpen
                width: parent.width; implicitHeight: akCol.implicitHeight + 20
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.borderStrong

                RowLayout {
                    id: akCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    spacing: 6
                    TextField {
                        id: akKey; Layout.fillWidth: true; implicitHeight: 28
                        placeholderText: "key (e.g. general.gaps_in)"
                        placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 12
                        background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: Theme.border }
                    }
                    TextField {
                        id: akVal; Layout.fillWidth: true; implicitHeight: 28
                        placeholderText: "value"
                        placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 12
                        background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: Theme.border }
                    }
                    ComboBox { id: akType; implicitWidth: 84; implicitHeight: 28; model: ["string", "bool", "int", "float"] }
                    Rectangle {
                        implicitWidth: akBtnT.implicitWidth + 16; implicitHeight: 28; radius: Theme.radiusSm
                        color: Theme.accent
                        Text { id: akBtnT; anchors.centerIn: parent; text: "Write"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (akKey.text.trim() !== "") {
                                    root.settingSaved(akKey.text.trim(), akVal.text, akType.currentText, 0)
                                    akKey.text = ""; akVal.text = ""; root.addKeyDrawerOpen = false
                                }
                            }
                        }
                    }
                }
            }

            // Grouped Flat Settings Tables (clean macOS/Omarchy architectural style)
            Repeater {
                model: root.filteredSections()

                Column {
                    id: secBlock
                    required property var modelData
                    width: parent.width
                    spacing: 6

                    Text {
                        topPadding: 4
                        textFormat: Text.PlainText
                        text: String(secBlock.modelData.name || "General").toUpperCase()
                        color: Theme.fgMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 0.8
                    }

                    Rectangle {
                        width: parent.width
                        implicitHeight: secRowsCol.implicitHeight
                        radius: Theme.radius
                        color: Theme.darkBg
                        border.width: 1
                        border.color: Theme.border
                        clip: true

                        Column {
                            id: secRowsCol
                            width: parent.width

                            Repeater {
                                model: secBlock.modelData.items || []

                                AppSettingRow {
                                    required property var modelData
                                    required property int index
                                    width: secRowsCol.width
                                    itemData: modelData
                                    configId: String(root.currentConfig && root.currentConfig.id || "")
                                    busy: root.busy
                                    pinned: Boolean(root.pinnedKeys[String(root.currentConfig && root.currentConfig.id || "") + "::" + String(modelData.key || "")])
                                    highlighted: root.highlightedKey !== "" && root.highlightedKey === String(modelData.key || "")
                                    showBottomDivider: index < ((secBlock.modelData.items || []).length - 1)
                                    onValueCommitted: function(k, v, t, occ) { root.settingSaved(k, v, t, occ) }
                                    onPinToggled: function(k, shouldPin) { if (root.currentConfig) root.pinSettingRequested(root.currentConfig.id, k, shouldPin) }
                                    onExplainRequested: function(k, lbl) { if (root.currentConfig) root.explainSettingRequested(root.currentConfig.id, k, lbl) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
