import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Built-in Omarchy Agent slide-over panel:
// - Powered natively by Omarchy's coding agents (Grok, Antigravity, Claude Code, Codex, OpenCode, Pi, etc.)
// - Zero manual API keys — uses your existing Omarchy agent accounts & default agent
// - Live streaming output preview, clickable Jump pills, Validated Apply Plan checklist,
//   Payload Privacy Inspector, and one-click "Open in Terminal" handoff
Rectangle {
    id: root

    property var validatedPlan: null // { title, changes: [...] }
    property var selectedChangeIndices: ({})
    property bool agentsDrawerOpen: false
    property bool payloadPreviewOpen: false
    property string activeContextLabel: "All Omarchy & Apps"

    signal askSubmitted(string prompt)
    signal auditRequested()
    signal applyPlanRequested(string title, var changes)
    signal jumpToSetting(string configId, string key)
    signal selectAgentRequested(string agentId)
    signal refreshAgentsRequested()
    signal openTerminalRequested(string prompt)
    signal closeRequested()

    onValidatedPlanChanged: {
        var sel = {}
        if (validatedPlan && Array.isArray(validatedPlan.changes)) {
            for (var i = 0; i < validatedPlan.changes.length; i++) {
                sel[i] = true
            }
        }
        selectedChangeIndices = sel
    }

    function installedAgentsList() {
        var out = []
        var list = Agent.availableAgents || []
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].installed) out.push(list[i])
        }
        return out
    }

    color: Theme.surface
    border.width: 1
    border.color: Theme.border

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header
        Rectangle {
            Layout.fillWidth: true
            height: 58
            color: Theme.surfaceElevated

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 10

                Rectangle {
                    width: 32; height: 32; radius: 9
                    color: Theme.withAlpha(Theme.accentSecondary, 0.18)
                    border.width: 1; border.color: Theme.withAlpha(Theme.accentSecondary, 0.45)
                    Text {
                        anchors.centerIn: parent
                        text: "\u{F0674}"
                        color: Theme.accentSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: 16
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Row {
                        spacing: 6
                        Text {
                            text: "Omarchy Agent"
                            color: Theme.fg
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: agTag.implicitWidth + 10
                            implicitHeight: 18
                            radius: 9
                            color: Theme.withAlpha(Agent.activeAgentId !== "" ? Theme.success : Theme.warning, 0.18)
                            Text {
                                id: agTag
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: Agent.activeAgentId !== "" ? Agent.activeAgentName : "No Agent"
                                color: Agent.activeAgentId !== "" ? Theme.success : Theme.warning
                                font.pixelSize: 10
                                font.family: Theme.monoFamily
                                font.bold: true
                            }
                        }
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: "Scope: " + root.activeContextLabel
                        color: Theme.fgMuted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        width: parent.width
                    }
                }

                // Open full interactive session in Omarchy Agent terminal
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: termMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F018D}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                    ToolTip.visible: termMa.containsMouse
                    ToolTip.text: "Open interactive Omarchy Agent terminal"
                    MouseArea { id: termMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openTerminalRequested(promptField.text.trim()) }
                }

                // Payload Privacy Inspector toggle
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: root.payloadPreviewOpen ? Theme.withAlpha(Theme.accent, 0.22) : (eyeMa.containsMouse ? Theme.surfaceHover : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0208}"; color: root.payloadPreviewOpen ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                    ToolTip.visible: eyeMa.containsMouse
                    ToolTip.text: "Inspect redacted context sent to agent"
                    MouseArea { id: eyeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.payloadPreviewOpen = !root.payloadPreviewOpen }
                }

                // Switch Agent / Accounts drawer toggle
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: root.agentsDrawerOpen ? Theme.withAlpha(Theme.accent, 0.22) : (gearMa.containsMouse ? Theme.surfaceHover : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0493}"; color: root.agentsDrawerOpen ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                    ToolTip.visible: gearMa.containsMouse
                    ToolTip.text: "Switch Omarchy Agent & Accounts"
                    MouseArea {
                        id: gearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.agentsDrawerOpen = !root.agentsDrawerOpen
                            if (root.agentsDrawerOpen) root.refreshAgentsRequested()
                        }
                    }
                }

                // Clear chat
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: clrMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F01B4}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: clrMa.containsMouse
                    ToolTip.text: "Clear conversation"
                    MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Agent.clearConversation(); root.validatedPlan = null } }
                }

                // Close panel
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: clsMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: "✕"; color: Theme.fgMuted; font.pixelSize: 13 }
                    MouseArea { id: clsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closeRequested() }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Inline Installed Omarchy Agent Switcher Strip (always 1-click accessible)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: agentStrip.implicitHeight + 14
            color: Theme.bg

            Flow {
                id: agentStrip
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 8
                spacing: 6

                // "Auto (Omarchy Default)" pill
                Rectangle {
                    readonly property bool active: Agent.preferredAgent === "default"
                    implicitWidth: defLbl.implicitWidth + 14; implicitHeight: 24; radius: 12
                    color: active ? Theme.withAlpha(Theme.accent, 0.22) : Theme.surface
                    border.width: 1; border.color: active ? Theme.accent : Theme.border
                    Text {
                        id: defLbl; anchors.centerIn: parent
                        text: "Auto"
                        color: active ? Theme.fg : Theme.fgMuted
                        font.pixelSize: 10; font.bold: active
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectAgentRequested("default") }
                }

                Repeater {
                    model: root.installedAgentsList()
                    Rectangle {
                        id: agPill
                        required property var modelData
                        readonly property bool active: Agent.preferredAgent === modelData.id || (Agent.preferredAgent === "default" && Agent.activeAgentId === modelData.id)
                        implicitWidth: agRow.implicitWidth + 14; implicitHeight: 24; radius: 12
                        color: active ? Theme.withAlpha(Theme.accentSecondary, 0.20) : Theme.surface
                        border.width: 1; border.color: active ? Theme.accentSecondary : Theme.border

                        Row {
                            id: agRow; anchors.centerIn: parent; spacing: 5
                            Rectangle {
                                visible: Boolean(agPill.modelData.signedIn)
                                width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: Theme.success
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: String(agPill.modelData.name || agPill.modelData.id)
                                color: agPill.active ? Theme.fg : Theme.fgMuted
                                font.pixelSize: 10; font.bold: agPill.active
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectAgentRequested(String(agPill.modelData.id))
                        }
                    }
                }
            }
        }

        // Expanded Omarchy Agent & Accounts Drawer
        Rectangle {
            visible: root.agentsDrawerOpen
            Layout.fillWidth: true
            implicitHeight: agCfgCol.implicitHeight + 24
            color: Theme.surfaceElevated

            Column {
                id: agCfgCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                spacing: 8

                RowLayout {
                    width: parent.width
                    Text {
                        Layout.fillWidth: true
                        text: "Omarchy Coding Agents (Zero API Keys)"
                        color: Theme.fg; font.pixelSize: 12; font.bold: true
                    }
                    Rectangle {
                        implicitWidth: rfAgT.implicitWidth + 12; implicitHeight: 22; radius: 6
                        color: Theme.surface; border.width: 1; border.color: Theme.border
                        Text { id: rfAgT; anchors.centerIn: parent; text: "Refresh"; color: Theme.fgMuted; font.pixelSize: 10 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshAgentsRequested() }
                    }
                }

                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Omadots executes your installed Omarchy agents directly using Omarchy's own accounts and defaults. No raw API keys needed."
                    color: Theme.fgMuted; font.pixelSize: 11
                }

                Repeater {
                    model: Agent.availableAgents || []

                    RowLayout {
                        required property var modelData
                        width: agCfgCol.width
                        spacing: 8

                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: modelData.installed ? (modelData.signedIn ? Theme.success : Theme.accent) : Theme.borderStrong
                        }
                        Column {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                textFormat: Text.PlainText
                                text: String(modelData.name || modelData.id) + (modelData.isOmarchyDefault ? " (Omarchy Default)" : "")
                                color: modelData.installed ? Theme.fg : Theme.fgMuted
                                font.pixelSize: 11; font.bold: modelData.installed
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: modelData.installed
                                    ? (modelData.signedIn ? ("Signed in · " + (modelData.activeAccount || "active")) : "Installed")
                                    : "Not installed"
                                color: Theme.fgMuted; font.pixelSize: 10
                            }
                        }
                        Rectangle {
                            visible: Boolean(modelData.accountProvider) && Boolean(modelData.installed) && !modelData.signedIn
                            implicitWidth: siT.implicitWidth + 12; implicitHeight: 22; radius: 6
                            color: Theme.surface; border.width: 1; border.color: Theme.border
                            Text { id: siT; anchors.centerIn: parent; text: "Sign In"; color: Theme.accent; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Agent.openAccountSignIn(String(modelData.accountProvider)) }
                        }
                        Rectangle {
                            visible: Boolean(modelData.installed)
                            implicitWidth: useT.implicitWidth + 12; implicitHeight: 22; radius: 6
                            color: Agent.activeAgentId === modelData.id ? Theme.withAlpha(Theme.accentSecondary, 0.22) : Theme.surface
                            border.width: 1; border.color: Agent.activeAgentId === modelData.id ? Theme.accentSecondary : Theme.border
                            Text {
                                id: useT; anchors.centerIn: parent
                                text: Agent.activeAgentId === modelData.id ? "Active" : "Use"
                                color: Agent.activeAgentId === modelData.id ? Theme.accentSecondary : Theme.fgMuted
                                font.pixelSize: 10; font.bold: Agent.activeAgentId === modelData.id
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectAgentRequested(String(modelData.id)) }
                        }
                    }
                }
            }
        }

        // Payload Privacy Preview Drawer
        Rectangle {
            visible: root.payloadPreviewOpen
            Layout.fillWidth: true
            height: 150
            color: Theme.bg
            border.width: 1; border.color: Theme.border

            ScrollView {
                anchors.fill: parent
                anchors.margins: 8
                TextArea {
                    readOnly: true
                    text: Agent.lastPayloadPreview !== "" ? Agent.lastPayloadPreview : "No context sent yet. Ask a question or run a performance audit to inspect the redacted JSON context."
                    color: Theme.fgMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: 10
                    wrapMode: TextArea.WrapAnywhere
                    background: Item {}
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Quick-Action Starter Prompts
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: quickRow.implicitHeight + 16
            color: Theme.surface

            Flow {
                id: quickRow
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                spacing: 6

                Rectangle {
                    implicitWidth: audTxt.implicitWidth + 18; implicitHeight: 28; radius: 14
                    color: Theme.withAlpha(Theme.accentSecondary, 0.18)
                    border.width: 1; border.color: Theme.withAlpha(Theme.accentSecondary, 0.5)
                    Text { id: audTxt; anchors.centerIn: parent; text: "⚡ Audit Performance"; color: Theme.accentSecondary; font.pixelSize: 11; font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: !Agent.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.auditRequested() }
                }

                Repeater {
                    model: [
                        { label: "Find font settings", prompt: "Where can I adjust fonts and text scaling across Omarchy and my terminals?" },
                        { label: "Lower latency", prompt: "Suggest the best low-latency and snappier responsiveness settings for Hyprland, terminals, and tmux." },
                        { label: "Efficiency & quiet", prompt: "Recommend settings to reduce GPU/CPU power draw, heat, and background overhead." }
                    ]
                    Rectangle {
                        required property var modelData
                        implicitWidth: qTxt.implicitWidth + 16; implicitHeight: 28; radius: 14
                        color: qMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                        border.width: 1; border.color: Theme.border
                        Text { id: qTxt; anchors.centerIn: parent; text: modelData.label; color: Theme.fgMuted; font.pixelSize: 11 }
                        MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; enabled: !Agent.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.askSubmitted(modelData.prompt) }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Chat Transcript + Live Streaming Preview
        ListView {
            id: chatList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 10
            clip: true
            model: Agent.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)

            header: Item {
                visible: Agent.messages.length === 0 && !Agent.busy
                width: chatList.width
                height: visible ? 170 : 0

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    spacing: 8
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "\u{F0674}"
                        color: Theme.accentSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: 28
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Ask your Omarchy Agent (" + Agent.activeAgentName + ") to locate any setting, explain trade-offs, or craft a one-click optimization bundle."
                        color: Theme.fgMuted
                        font.pixelSize: 12
                    }
                }
            }

            footer: Rectangle {
                visible: Agent.busy
                width: chatList.width
                implicitHeight: visible ? (streamCol.implicitHeight + 18) : 0
                radius: 10
                color: Theme.surfaceElevated
                border.width: 1
                border.color: Theme.withAlpha(Theme.accentSecondary, 0.5)

                Column {
                    id: streamCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    spacing: 6
                    Text {
                        text: Agent.activeAgentName + " is analyzing…"
                        color: Theme.accentSecondary
                        font.pixelSize: 11
                        font.bold: true
                    }
                    Text {
                        visible: Agent.streamingPreview !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: Agent.streamingPreview
                        color: Theme.fgMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: 11
                    }
                }
            }

            delegate: Rectangle {
                id: bubble
                required property var modelData
                readonly property bool isUser: modelData.role === "user"
                width: chatList.width
                implicitHeight: bubbleCol.implicitHeight + 18
                radius: 10
                color: isUser ? Theme.withAlpha(Theme.accent, 0.14) : Theme.surfaceElevated
                border.width: 1
                border.color: isUser ? Theme.withAlpha(Theme.accent, 0.35) : Theme.border

                Column {
                    id: bubbleCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            textFormat: Text.PlainText
                            text: String(bubble.modelData.sender || (bubble.isUser ? "You" : Agent.activeAgentName))
                            color: bubble.isUser ? Theme.accent : Theme.accentSecondary
                            font.pixelSize: 11; font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: String(bubble.modelData.time || "")
                            color: Theme.fgMuted; font.pixelSize: 10; font.family: Theme.monoFamily
                        }
                    }

                    TextEdit {
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        text: String(bubble.modelData.content || "")
                        color: Theme.fg
                        font.pixelSize: 12
                    }

                    Flow {
                        visible: Array.isArray(bubble.modelData.links) && bubble.modelData.links.length > 0
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Array.isArray(bubble.modelData.links) ? bubble.modelData.links : []
                            Rectangle {
                                required property var modelData
                                implicitWidth: lnkTxt.implicitWidth + 16; implicitHeight: 24; radius: 12
                                color: Theme.withAlpha(Theme.accent, 0.16)
                                border.width: 1; border.color: Theme.withAlpha(Theme.accent, 0.45)
                                Text {
                                    id: lnkTxt; anchors.centerIn: parent; textFormat: Text.PlainText
                                    text: "↗ " + String(modelData.label || modelData.key || modelData.configId)
                                    color: Theme.accent; font.pixelSize: 11; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.jumpToSetting(String(modelData.configId || ""), String(modelData.key || ""))
                                }
                            }
                        }
                    }
                }
            }
        }

        // Validated Structured Apply Plan Card
        Rectangle {
            visible: root.validatedPlan !== null && Array.isArray(root.validatedPlan.changes) && root.validatedPlan.changes.length > 0
            Layout.fillWidth: true
            Layout.margins: 10
            Layout.topMargin: 0
            implicitHeight: Math.min(planCol.implicitHeight + 20, 260)
            radius: 11
            color: Theme.withAlpha(Theme.success, 0.08)
            border.width: 1; border.color: Theme.withAlpha(Theme.success, 0.45)

            ScrollView {
                anchors.fill: parent
                anchors.margins: 10
                clip: true

                Column {
                    id: planCol
                    width: parent.width
                    spacing: 8

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                            text: "Validated Apply Plan: " + String(root.validatedPlan && root.validatedPlan.title || "Recommendations")
                            color: Theme.success; font.pixelSize: 12; font.bold: true
                        }
                        Text { text: "Auto-backed up"; color: Theme.fgMuted; font.pixelSize: 10 }
                    }

                    Repeater {
                        model: (root.validatedPlan && Array.isArray(root.validatedPlan.changes)) ? root.validatedPlan.changes : []

                        Rectangle {
                            id: chRow
                            required property var modelData
                            required property int index
                            readonly property bool checked: Boolean(root.selectedChangeIndices[index])

                            width: planCol.width
                            implicitHeight: chInner.implicitHeight + 12
                            radius: 8; color: Theme.surface
                            border.width: 1; border.color: checked ? Theme.withAlpha(Theme.success, 0.5) : Theme.border

                            RowLayout {
                                id: chInner
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
                                spacing: 8

                                Rectangle {
                                    width: 18; height: 18; radius: 5
                                    color: chRow.checked ? Theme.success : Theme.bg
                                    border.width: 1; border.color: chRow.checked ? Theme.success : Theme.borderStrong
                                    Text { visible: chRow.checked; anchors.centerIn: parent; text: "✓"; color: Theme.bg; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var next = Object.assign({}, root.selectedChangeIndices)
                                            next[chRow.index] = !chRow.checked
                                            root.selectedChangeIndices = next
                                        }
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                        text: String(chRow.modelData.configName || chRow.modelData.configId) + " · " + String(chRow.modelData.label || chRow.modelData.key)
                                        color: Theme.fg; font.pixelSize: 11; font.bold: true
                                    }
                                    Text {
                                        width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                        text: String(chRow.modelData.currentValue) + "  →  " + String(chRow.modelData.proposedValue)
                                        color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                                    }
                                    Text {
                                        visible: String(chRow.modelData.reason || "") !== ""
                                        width: parent.width; textFormat: Text.PlainText; wrapMode: Text.WordWrap
                                        text: String(chRow.modelData.reason || "")
                                        color: Theme.fgMuted; font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        width: parent.width; spacing: 8
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: disTxt.implicitWidth + 16; implicitHeight: 28; radius: 7
                            color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                            Text { id: disTxt; anchors.centerIn: parent; text: "Dismiss"; color: Theme.fgMuted; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.validatedPlan = null }
                        }
                        Rectangle {
                            implicitWidth: appTxt.implicitWidth + 18; implicitHeight: 28; radius: 7
                            color: Theme.success
                            Text { id: appTxt; anchors.centerIn: parent; text: "Apply Selected as Bundle"; color: Theme.bg; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var chosen = []
                                    var list = root.validatedPlan.changes || []
                                    for (var i = 0; i < list.length; i++) {
                                        if (root.selectedChangeIndices[i]) chosen.push(list[i])
                                    }
                                    if (chosen.length > 0) {
                                        root.applyPlanRequested(String(root.validatedPlan.title || "Agent Optimization"), chosen)
                                        root.validatedPlan = null
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Error banner
        Rectangle {
            visible: Agent.errorText !== ""
            Layout.fillWidth: true
            Layout.margins: 10; Layout.topMargin: 0
            implicitHeight: errTxt.implicitHeight + 14
            radius: 8
            color: Theme.withAlpha(Theme.danger, 0.14)
            border.width: 1; border.color: Theme.withAlpha(Theme.danger, 0.45)
            Text {
                id: errTxt; anchors.fill: parent; anchors.margins: 7
                textFormat: Text.PlainText; wrapMode: Text.WordWrap
                text: Agent.errorText; color: Theme.danger; font.pixelSize: 11
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Bottom Prompt Composer
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 8

            TextField {
                id: promptField
                Layout.fillWidth: true
                implicitHeight: 38
                placeholderText: Agent.busy ? (Agent.activeAgentName + " is working…") : ("Ask " + Agent.activeAgentName + " to find or optimize settings…")
                placeholderTextColor: Theme.fgMuted
                color: Theme.fg; font.pixelSize: 13
                enabled: !Agent.busy
                background: Rectangle {
                    radius: 9; color: Theme.bg
                    border.width: 1; border.color: promptField.activeFocus ? Theme.accentSecondary : Theme.border
                }
                onAccepted: {
                    if (text.trim() !== "") {
                        root.askSubmitted(text.trim())
                        text = ""
                    }
                }
            }

            Rectangle {
                implicitWidth: sendTxt.implicitWidth + 20; implicitHeight: 38; radius: 9
                color: Agent.busy ? Theme.danger : Theme.accentSecondary
                Text { id: sendTxt; anchors.centerIn: parent; text: Agent.busy ? "Stop" : "Ask"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (Agent.busy) Agent.cancel()
                        else if (promptField.text.trim() !== "") {
                            root.askSubmitted(promptField.text.trim())
                            promptField.text = ""
                        }
                    }
                }
            }
        }
    }
}
