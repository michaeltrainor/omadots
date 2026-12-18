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
    property var pinnedKeys: ({}) // map of "configId::key" -> true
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
    signal optimizeWithAgentRequested(string configId, string configName)
    signal generateSchemaWithAgentRequested(string configId, string configName)

    readonly property color accentBrand: Theme.parseColorOr(String(currentConfig && currentConfig.brandColor || ""), Theme.accent)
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
            var items = (sec && Array.isArray(sec.items)) ? sec.items : []
            for (var i = 0; i < items.length; i++) {
                var it = items[i]
                if (!q) {
                    matched.push(it)
                } else {
                    var hay = (String(it.label || "") + " " + String(it.key || "") + " " + String(it.description || "") + " " + String(it.value || "")).toLowerCase()
                    if (hay.indexOf(q) !== -1) matched.push(it)
                }
            }
            if (matched.length > 0) {
                out.push({ name: sec.name, items: matched })
            }
        }
        return out
    }

    spacing: 0

    // Branded App / System Module Header Bar
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: headerRow.implicitHeight + 28
        color: Theme.withAlpha(root.accentBrand, 0.08)

        Rectangle {
            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
            width: 3; color: root.accentBrand
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: Theme.border
        }

        RowLayout {
            id: headerRow
            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 24; anchors.rightMargin: 20
            spacing: 14

            AppBrandIcon {
                tileSize: 42
                iconSource: String(root.currentConfig && root.currentConfig.iconSource || "")
                iconGlyph: String(root.currentConfig && root.currentConfig.icon || "\u{F062E}")
                brandColor: root.accentBrand
            }

            Column {
                Layout.fillWidth: true
                spacing: 3
                Row {
                    spacing: 8
                    Text {
                        textFormat: Text.PlainText
                        text: String(root.currentConfig && root.currentConfig.name || "")
                        color: Theme.fg; font.pixelSize: 18; font.bold: true
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: fmtT.implicitWidth + 12; implicitHeight: 20; radius: 10
                        color: Theme.withAlpha(root.accentBrand, 0.18)
                        Text {
                            id: fmtT; anchors.centerIn: parent; textFormat: Text.PlainText
                            text: root.isSysMod ? "OMARCHY LIVE" : String(root.currentConfig && (root.currentConfig.detectedFormat || root.currentConfig.format) || "AUTO").toUpperCase()
                            color: root.accentBrand; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true
                        }
                    }
                }
                Text {
                    width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                    text: String(root.currentConfig && root.currentConfig.displayPath || "") +
                          (root.currentConfig && !root.currentConfig.exists && !root.isSysMod ? "  (will be created on first change)" : "")
                    color: Theme.fgMuted; font.pixelSize: 12; font.family: Theme.monoFamily
                }
            }

            // Grok Optimize button for this specific app/module
            Rectangle {
                implicitWidth: gOptRow.implicitWidth + 18; implicitHeight: 32; radius: 8
                color: Theme.withAlpha(Theme.accentSecondary, 0.16)
                border.width: 1; border.color: Theme.withAlpha(Theme.accentSecondary, 0.45)
                Row {
                    id: gOptRow; anchors.centerIn: parent; spacing: 6
                    Text { text: "\u{F0674}"; color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    Text { text: "Tune with Agent"; color: Theme.accentSecondary; font.pixelSize: 12; font.bold: true }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.currentConfig) root.optimizeWithAgentRequested(root.currentConfig.id, root.currentConfig.name)
                }
            }

            // Reload button
            Rectangle {
                visible: Boolean(root.currentConfig && root.currentConfig.reload)
                implicitWidth: 32; implicitHeight: 32; radius: 8
                color: relMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "\u{F0450}"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 15 }
                ToolTip.visible: relMa.containsMouse
                ToolTip.text: "Reload: " + String(root.currentConfig && root.currentConfig.reload || "")
                MouseArea { id: relMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.reloadRequested() }
            }

            // Backups drawer toggle
            Rectangle {
                visible: !root.isSysMod
                implicitWidth: 32; implicitHeight: 32; radius: 8
                color: root.backupsDrawerOpen ? Theme.withAlpha(root.accentBrand, 0.22) : (bakMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated)
                border.width: 1; border.color: root.backupsDrawerOpen ? root.accentBrand : Theme.border
                Text { anchors.centerIn: parent; text: "\u{F006F}"; color: root.backups.length > 0 ? Theme.fg : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 15 }
                ToolTip.visible: bakMa.containsMouse; ToolTip.text: "File Backups (" + root.backups.length + ")"
                MouseArea {
                    id: bakMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.backupsDrawerOpen = !root.backupsDrawerOpen; if (root.backupsDrawerOpen) { root.gitDrawerOpen = false; root.addKeyDrawerOpen = false } }
                }
            }

            // Git drawer toggle
            Rectangle {
                visible: !root.isSysMod
                implicitWidth: 32; implicitHeight: 32; radius: 8
                color: root.gitDrawerOpen ? Theme.withAlpha(root.accentBrand, 0.22) : (gitMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated)
                border.width: 1; border.color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : (root.gitDrawerOpen ? root.accentBrand : Theme.border)
                Text {
                    anchors.centerIn: parent; text: "\u{F062C}"
                    color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : (root.gitInfo && root.gitInfo.tracked ? root.accentBrand : Theme.fgMuted)
                    font.family: Theme.monoFamily; font.pixelSize: 15
                }
                ToolTip.visible: gitMa.containsMouse; ToolTip.text: "Git Status & Commit"
                MouseArea {
                    id: gitMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.gitDrawerOpen = !root.gitDrawerOpen; if (root.gitDrawerOpen) { root.backupsDrawerOpen = false; root.addKeyDrawerOpen = false } }
                }
            }

            // Open raw file in editor
            Rectangle {
                visible: !root.isSysMod
                implicitWidth: 32; implicitHeight: 32; radius: 8
                color: rawOpenMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "\u{F03CC}"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 14 }
                ToolTip.visible: rawOpenMa.containsMouse; ToolTip.text: "Open raw config in editor"
                MouseArea { id: rawOpenMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.currentConfig) root.openRawFileRequested(root.currentConfig.path) }
            }
        }
    }

    // Main Scrollable Body
    ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        Column {
            width: parent.width - 48
            x: 24
            y: 16
            spacing: 14
            bottomPadding: 36

            // Filter + Raw Mode + Add Key toolbar
            RowLayout {
                width: parent.width
                spacing: 8

                TextField {
                    id: localSearch
                    Layout.fillWidth: true
                    implicitHeight: 36
                    placeholderText: "Filter settings in " + String(root.currentConfig && root.currentConfig.name || "this module") + "…"
                    placeholderTextColor: Theme.fgMuted
                    text: root.filterQuery
                    color: Theme.fg
                    font.pixelSize: 13
                    onTextEdited: root.filterQuery = text
                    background: Rectangle {
                        radius: 9; color: Theme.surface
                        border.width: 1; border.color: localSearch.activeFocus ? root.accentBrand : Theme.border
                    }
                }

                Rectangle {
                    visible: !root.isSysMod && Boolean(root.currentConfig && root.currentConfig.curatedOnly && (root.showAllRaw || Number(root.currentConfig.hiddenRawCount || 0) > 0))
                    implicitWidth: rawModeTxt.implicitWidth + 20; implicitHeight: 36; radius: 9
                    color: root.showAllRaw ? Theme.withAlpha(root.accentBrand, 0.20) : Theme.surface
                    border.width: 1; border.color: root.showAllRaw ? root.accentBrand : Theme.border
                    Text {
                        id: rawModeTxt; anchors.centerIn: parent; textFormat: Text.PlainText
                        text: root.showAllRaw ? "{ } Curated View" : ("{ } +" + Number(root.currentConfig && root.currentConfig.hiddenRawCount || 0) + " Raw")
                        color: root.showAllRaw ? root.accentBrand : Theme.fgMuted
                        font.pixelSize: 12; font.bold: root.showAllRaw
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleRawRequested() }
                }

                Rectangle {
                    visible: !root.isSysMod && Boolean(root.currentConfig && !root.currentConfig.isPreset)
                    implicitWidth: gSchTxt.implicitWidth + 18; implicitHeight: 36; radius: 9
                    color: Theme.surface; border.width: 1; border.color: Theme.border
                    Text { id: gSchTxt; anchors.centerIn: parent; text: "✨ Curate with Agent"; color: Theme.accentSecondary; font.pixelSize: 12 }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.currentConfig) root.generateSchemaWithAgentRequested(root.currentConfig.id, root.currentConfig.name)
                    }
                }

                Rectangle {
                    visible: !root.isSysMod
                    implicitWidth: addKTxt.implicitWidth + 18; implicitHeight: 36; radius: 9
                    color: root.addKeyDrawerOpen ? Theme.withAlpha(root.accentBrand, 0.18) : Theme.surface
                    border.width: 1; border.color: root.addKeyDrawerOpen ? root.accentBrand : Theme.border
                    Text { id: addKTxt; anchors.centerIn: parent; text: "+ Add Key"; color: Theme.fg; font.pixelSize: 12 }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.addKeyDrawerOpen = !root.addKeyDrawerOpen; if (root.addKeyDrawerOpen) { root.backupsDrawerOpen = false; root.gitDrawerOpen = false } }
                    }
                }
            }

            // Inline Backups Drawer
            Rectangle {
                visible: root.backupsDrawerOpen
                width: parent.width
                implicitHeight: bakCol.implicitHeight + 24
                radius: 11; color: Theme.surfaceElevated; border.width: 1; border.color: Theme.borderStrong

                Column {
                    id: bakCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        width: parent.width
                        Text { Layout.fillWidth: true; text: "Automatic File Backups (" + root.backups.length + ")"; color: Theme.fg; font.pixelSize: 13; font.bold: true }
                        Rectangle {
                            visible: root.backups.length > 0
                            implicitWidth: revT.implicitWidth + 16; implicitHeight: 26; radius: 7
                            color: Theme.accent
                            Text { id: revT; anchors.centerIn: parent; text: "Revert Latest"; color: Theme.bg; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.restoreBackupRequested("") }
                        }
                    }

                    Text {
                        visible: root.backups.length === 0
                        text: "No backups yet — Omadots snapshots this file automatically before every save."
                        color: Theme.fgMuted; font.pixelSize: 12
                    }

                    Repeater {
                        model: root.backups.slice(0, 8)
                        RowLayout {
                            required property var modelData
                            width: bakCol.width
                            spacing: 8
                            Text {
                                Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                                text: String(modelData.name || "") + "  (" + String(modelData.size || 0) + " B)"
                                color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                            }
                            Rectangle {
                                implicitWidth: rstT.implicitWidth + 14; implicitHeight: 24; radius: 6
                                color: Theme.surface; border.width: 1; border.color: Theme.border
                                Text { id: rstT; anchors.centerIn: parent; text: "Restore"; color: Theme.fg; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.restoreBackupRequested(String(modelData.name || "")) }
                            }
                        }
                    }
                }
            }

            // Inline Git Drawer
            Rectangle {
                visible: root.gitDrawerOpen
                width: parent.width
                implicitHeight: gitCol.implicitHeight + 24
                radius: 11; color: Theme.surfaceElevated; border.width: 1; border.color: Theme.borderStrong

                Column {
                    id: gitCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 8

                    Text {
                        visible: !(root.gitInfo && root.gitInfo.tracked)
                        text: "This config file is not inside a Git repository."
                        color: Theme.fgMuted; font.pixelSize: 12
                    }

                    Column {
                        visible: Boolean(root.gitInfo && root.gitInfo.tracked)
                        width: parent.width
                        spacing: 8

                        Text {
                            textFormat: Text.PlainText
                            text: "Branch: " + String(root.gitInfo && root.gitInfo.branch || "HEAD") + "  ·  " + String(root.gitInfo && root.gitInfo.displayRepoRoot || "")
                            color: Theme.fg; font.pixelSize: 13; font.bold: true
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: (root.gitInfo && root.gitInfo.dirty)
                                ? (Number(root.gitInfo.changedCount || 0) + " uncommitted change(s)")
                                : "Working tree clean"
                            color: (root.gitInfo && root.gitInfo.dirty) ? Theme.warning : Theme.success
                            font.pixelSize: 12; font.bold: true
                        }
                        TextField {
                            id: gitMsgInput
                            visible: Boolean(root.gitInfo && root.gitInfo.dirty)
                            width: parent.width; implicitHeight: 34
                            placeholderText: "Commit message…"
                            placeholderTextColor: Theme.fgMuted
                            color: Theme.fg; font.pixelSize: 12
                            background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                        }
                        RowLayout {
                            visible: Boolean(root.gitInfo && root.gitInfo.dirty)
                            width: parent.width; spacing: 8
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                visible: Boolean(root.gitInfo && root.gitInfo.fileDirty)
                                implicitWidth: cfT.implicitWidth + 18; implicitHeight: 30; radius: 7
                                color: Theme.accent
                                Text { id: cfT; anchors.centerIn: parent; text: "Commit File"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var m = gitMsgInput.text.trim() || ("Update " + String(root.currentConfig.name))
                                        root.gitCommitRequested(m, "file")
                                        gitMsgInput.text = ""
                                    }
                                }
                            }
                            Rectangle {
                                implicitWidth: caT.implicitWidth + 18; implicitHeight: 30; radius: 7
                                color: root.commitAllArmed ? Theme.danger : Theme.surface
                                border.width: 1; border.color: root.commitAllArmed ? Theme.danger : Theme.border
                                Text {
                                    id: caT; anchors.centerIn: parent
                                    text: root.commitAllArmed ? "Confirm Commit All" : "Commit Repo"
                                    color: root.commitAllArmed ? Theme.bg : Theme.fg
                                    font.pixelSize: 12; font.bold: root.commitAllArmed
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!root.commitAllArmed) {
                                            root.commitAllArmed = true
                                        } else {
                                            var m = gitMsgInput.text.trim() || ("Update " + String(root.currentConfig.name))
                                            root.gitCommitRequested(m, "all")
                                            gitMsgInput.text = ""
                                            root.commitAllArmed = false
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
                width: parent.width
                implicitHeight: akCol.implicitHeight + 24
                radius: 11; color: Theme.surfaceElevated; border.width: 1; border.color: Theme.borderStrong

                Column {
                    id: akCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 8

                    Text { text: "Add Custom Config Key"; color: Theme.fg; font.pixelSize: 13; font.bold: true }
                    RowLayout {
                        width: parent.width; spacing: 8
                        TextField {
                            id: akKey; Layout.fillWidth: true; implicitHeight: 34
                            placeholderText: "Key (e.g. font.size or general.gaps_in)"
                            placeholderTextColor: Theme.fgMuted; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                            background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                        }
                        TextField {
                            id: akVal; Layout.fillWidth: true; implicitHeight: 34
                            placeholderText: "Value"
                            placeholderTextColor: Theme.fgMuted; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                            background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                        }
                        ComboBox {
                            id: akType; implicitWidth: 92; implicitHeight: 34
                            model: ["string", "bool", "int", "float"]
                        }
                        Rectangle {
                            implicitWidth: akBtnT.implicitWidth + 18; implicitHeight: 34; radius: 8
                            color: root.accentBrand
                            Text { id: akBtnT; anchors.centerIn: parent; text: "Write"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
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
            }

            // Grouped Settings Sections
            Repeater {
                model: root.filteredSections()

                Column {
                    id: secBlock
                    required property var modelData
                    width: parent.width
                    spacing: 8

                    Text {
                        topPadding: 6
                        textFormat: Text.PlainText
                        text: String(secBlock.modelData.name || "General").toUpperCase()
                        color: Theme.fgMuted
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 0.8
                    }

                    Repeater {
                        model: secBlock.modelData.items || []

                        AppSettingRow {
                            required property var modelData
                            width: secBlock.width
                            itemData: modelData
                            configId: String(root.currentConfig && root.currentConfig.id || "")
                            brandAccent: root.accentBrand
                            busy: root.busy
                            pinned: Boolean(root.pinnedKeys[String(root.currentConfig && root.currentConfig.id || "") + "::" + String(modelData.key || "")])
                            highlighted: root.highlightedKey !== "" && root.highlightedKey === String(modelData.key || "")
                            onValueCommitted: function(k, v, t, occ) {
                                root.settingSaved(k, v, t, occ)
                            }
                            onPinToggled: function(k, shouldPin) {
                                if (root.currentConfig) root.pinSettingRequested(root.currentConfig.id, k, shouldPin)
                            }
                        }
                    }
                }
            }
        }
    }
}
