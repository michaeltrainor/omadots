import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Crisp, Omarchy-themed Agent Panel powered by our direct Prompt Library.
// Zero API keys, zero emojis, pure colors.toml styling.
Rectangle {
    id: root

    property var validatedPlan: null
    property var selectedChangeIndices: ({})
    property var goalPresets: []
    property int lastEstimatedTokens: 0
    property bool agentsDrawerOpen: false
    property bool payloadPreviewOpen: false
    property string activeContextLabel: "All Omarchy & Apps"

    signal locateSubmitted(string query)
    signal auditRequested()
    signal goalPresetRequested(string goalId, string goalLabel)
    signal applyPlanRequested(string title, var changes)
    signal jumpToSetting(string configId, string key)
    signal selectAgentRequested(string agentId)
    signal refreshAgentsRequested()
    signal openTerminalRequested(string prompt)
    signal closeRequested()

    onValidatedPlanChanged: {
        var sel = {}
        if (validatedPlan && ((validatedPlan.changes) && typeof (validatedPlan.changes).length === "number" && typeof (validatedPlan.changes) !== "string")) {
            for (var i = 0; i < validatedPlan.changes.length; i++) sel[i] = true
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

    color: Theme.darkBg

    Rectangle {
        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
        width: 1; color: Theme.border
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 1
        spacing: 0

        // Compact 44px Header (aligned with top command bar)
        Rectangle {
            Layout.fillWidth: true
            height: 44
            color: Theme.darkBg

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 8
                spacing: 8

                Text { text: "\u{F0674}"; color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 14 }
                Text {
                    text: "Agent"
                    color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText; elide: Text.ElideRight
                    text: "· " + Agent.activeAgentName
                    color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                }

                // Terminal handoff
                Rectangle {
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: termMa.containsMouse ? Theme.lighterBg : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F018D}"; color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: termMa.containsMouse; ToolTip.text: "Open interactive Omarchy Agent terminal"
                    MouseArea { id: termMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openTerminalRequested(promptField.text.trim()) }
                }

                // Prompt payload inspector
                Rectangle {
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: root.payloadPreviewOpen ? Theme.selection : (eyeMa.containsMouse ? Theme.lighterBg : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0208}"; color: root.payloadPreviewOpen ? Theme.accent : Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: eyeMa.containsMouse; ToolTip.text: "Inspect minimal prompt context (" + root.lastEstimatedTokens + " est. tokens)"
                    MouseArea { id: eyeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.payloadPreviewOpen = !root.payloadPreviewOpen }
                }

                // Agents & accounts list
                Rectangle {
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: root.agentsDrawerOpen ? Theme.selection : (gearMa.containsMouse ? Theme.lighterBg : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0493}"; color: root.agentsDrawerOpen ? Theme.accent : Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: gearMa.containsMouse; ToolTip.text: "Installed Omarchy Agents & Accounts"
                    MouseArea {
                        id: gearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.agentsDrawerOpen = !root.agentsDrawerOpen; if (root.agentsDrawerOpen) root.refreshAgentsRequested() }
                    }
                }

                // Clear transcript
                Rectangle {
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: clrMa.containsMouse ? Theme.lighterBg : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F01B4}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 12 }
                    ToolTip.visible: clrMa.containsMouse; ToolTip.text: "Clear transcript"
                    MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Agent.clearConversation(); root.validatedPlan = null } }
                }

                // Close
                Rectangle {
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: clsMa.containsMouse ? Theme.lighterBg : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F0156}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    MouseArea { id: clsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closeRequested() }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Installed Omarchy Agent Switcher Strip
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: agentStrip.implicitHeight + 12
            color: Theme.darkerBg

            Flow {
                id: agentStrip
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 6
                spacing: 4

                Rectangle {
                    readonly property bool active: Agent.preferredAgent === "default"
                    implicitWidth: defLbl.implicitWidth + 12; implicitHeight: 22; radius: Theme.radiusSm
                    color: active ? Theme.accent : Theme.darkBg
                    border.width: 1; border.color: active ? Theme.accent : Theme.border
                    Text {
                        id: defLbl; anchors.centerIn: parent; text: "Auto"
                        color: active ? Theme.onAccent : Theme.fgSecondary
                        font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: active
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectAgentRequested("default") }
                }

                Repeater {
                    model: root.installedAgentsList()
                    Rectangle {
                        id: agPill
                        required property var modelData
                        readonly property bool active: Agent.preferredAgent === modelData.id || (Agent.preferredAgent === "default" && Agent.activeAgentId === modelData.id)
                        implicitWidth: agRow.implicitWidth + 12; implicitHeight: 22; radius: Theme.radiusSm
                        color: active ? Theme.selection : Theme.darkBg
                        border.width: 1; border.color: active ? Theme.accent : Theme.border

                        Row {
                            id: agRow; anchors.centerIn: parent; spacing: 4
                            Rectangle {
                                visible: Boolean(agPill.modelData.signedIn)
                                width: 5; height: 5; radius: 2.5; anchors.verticalCenter: parent.verticalCenter
                                color: Theme.success
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: String(agPill.modelData.name || agPill.modelData.id)
                                color: agPill.active ? Theme.fgBright : Theme.fgSecondary
                                font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: agPill.active
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectAgentRequested(String(agPill.modelData.id)) }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Expandable Omarchy Agents & Accounts Drawer
        Rectangle {
            visible: root.agentsDrawerOpen
            Layout.fillWidth: true
            implicitHeight: agCfgCol.implicitHeight + 20
            color: Theme.bg

            Column {
                id: agCfgCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                spacing: 6

                RowLayout {
                    width: parent.width
                    Text { Layout.fillWidth: true; text: "OMARCHY AGENTS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true }
                    Text {
                        text: "Refresh"; color: Theme.accent; font.family: Theme.fontFamily; font.pixelSize: 11
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshAgentsRequested() }
                    }
                }

                Repeater {
                    model: Agent.availableAgents || []
                    RowLayout {
                        required property var modelData
                        width: agCfgCol.width; spacing: 8
                        Rectangle { width: 6; height: 6; radius: 3; color: modelData.installed ? (modelData.signedIn ? Theme.success : Theme.accent) : Theme.muted }
                        Text {
                            Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                            text: String(modelData.name || modelData.id) + (modelData.signedIn ? " · signed in" : (modelData.installed ? " · installed" : " · absent"))
                            color: modelData.installed ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily; font.pixelSize: 11
                        }
                        Text {
                            visible: Boolean(modelData.accountProvider) && Boolean(modelData.installed) && !modelData.signedIn
                            text: "Sign in"; color: Theme.accent; font.family: Theme.fontFamily; font.pixelSize: 11
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Agent.openAccountSignIn(String(modelData.accountProvider)) }
                        }
                    }
                }
            }
        }

        // Minimal Prompt Context Inspector
        Rectangle {
            visible: root.payloadPreviewOpen
            Layout.fillWidth: true
            height: 150
            color: Theme.darkerBg

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 8; spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "SENT CONTEXT (REDACTED)"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: root.lastEstimatedTokens > 0
                        text: "~" + root.lastEstimatedTokens + " tokens"
                        color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 10
                    }
                }
                ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    TextArea {
                        readOnly: true
                        text: Agent.lastPayloadPreview !== "" ? Agent.lastPayloadPreview : "Run any task to inspect the minimal context slice sent to the agent."
                        color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 10
                        wrapMode: TextArea.WrapAnywhere; background: Item {}
                    }
                }
            }
        }

        // Direct Prompt Library Task Bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: taskCol.implicitHeight + 16
            color: Theme.bg

            Column {
                id: taskCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                spacing: 6

                Text { text: "DIRECT TASKS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true }

                Flow {
                    width: parent.width; spacing: 5

                    Rectangle {
                        implicitWidth: audT.implicitWidth + 14; implicitHeight: 24; radius: Theme.radiusSm
                        color: Theme.accent
                        Text { id: audT; anchors.centerIn: parent; text: "Performance Audit"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; enabled: !Agent.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.auditRequested() }
                    }

                    Repeater {
                        model: root.goalPresets
                        Rectangle {
                            required property var modelData
                            implicitWidth: gT.implicitWidth + 14; implicitHeight: 24; radius: Theme.radiusSm
                            color: gMa.containsMouse ? Theme.selection : Theme.lighterBg
                            border.width: 1; border.color: Theme.border
                            Text { id: gT; anchors.centerIn: parent; textFormat: Text.PlainText; text: String(modelData.label || ""); color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 11 }
                            MouseArea {
                                id: gMa; anchors.fill: parent; hoverEnabled: true; enabled: !Agent.busy; cursorShape: Qt.PointingHandCursor
                                onClicked: root.goalPresetRequested(String(modelData.id || ""), String(modelData.label || ""))
                            }
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Transcript + Live Streaming Preview
        ListView {
            id: chatList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 8
            clip: true
            model: Agent.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)

            header: Item {
                visible: Agent.messages.length === 0 && !Agent.busy
                width: chatList.width
                height: visible ? 120 : 0
                Column {
                    anchors.centerIn: parent; width: parent.width - 16; spacing: 6
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Pick a direct task above, click '?' on any setting row, or ask to locate & configure anything across Omarchy."
                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12
                    }
                }
            }

            footer: Rectangle {
                visible: Agent.busy
                width: chatList.width
                implicitHeight: visible ? (streamCol.implicitHeight + 16) : 0
                radius: Theme.radiusSm
                color: Theme.darkerBg
                border.width: 1; border.color: Theme.accent

                Column {
                    id: streamCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                    spacing: 4
                    Text {
                        text: Agent.activeAgentName + " running…"
                        color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                    }
                    Text {
                        visible: Agent.streamingPreview !== ""
                        width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                        text: Agent.streamingPreview
                        color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                    }
                }
            }

            delegate: Rectangle {
                id: bubble
                required property var modelData
                readonly property bool isUser: modelData.role === "user"
                width: chatList.width
                implicitHeight: bubbleCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: isUser ? Theme.selection : Theme.bg
                border.width: 1; border.color: Theme.border

                Column {
                    id: bubbleCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                    spacing: 5

                    RowLayout {
                        width: parent.width
                        Text {
                            textFormat: Text.PlainText
                            text: String(bubble.modelData.sender || (bubble.isUser ? "You" : Agent.activeAgentName))
                            color: bubble.isUser ? Theme.fgBright : Theme.accent
                            font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text { text: String(bubble.modelData.time || ""); color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                    }

                    TextEdit {
                        width: parent.width; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap
                        text: String(bubble.modelData.content || "")
                        color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 12
                    }

                    Flow {
                        visible: ((bubble.modelData.links) && typeof (bubble.modelData.links).length === "number" && typeof (bubble.modelData.links) !== "string") && bubble.modelData.links.length > 0
                        width: parent.width; spacing: 4
                        Repeater {
                            model: ((bubble.modelData.links) && typeof (bubble.modelData.links).length === "number" && typeof (bubble.modelData.links) !== "string") ? bubble.modelData.links : []
                            Rectangle {
                                required property var modelData
                                implicitWidth: lnkTxt.implicitWidth + 12; implicitHeight: 22; radius: Theme.radiusSm
                                color: Theme.lighterBg; border.width: 1; border.color: Theme.accent
                                Text {
                                    id: lnkTxt; anchors.centerIn: parent; textFormat: Text.PlainText
                                    text: String(modelData.label || modelData.key || modelData.configId) + " ->"
                                    color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11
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
            visible: root.validatedPlan !== null && ((root.validatedPlan.changes) && typeof (root.validatedPlan.changes).length === "number" && typeof (root.validatedPlan.changes) !== "string") && root.validatedPlan.changes.length > 0
            Layout.fillWidth: true
            Layout.margins: 10; Layout.topMargin: 0
            implicitHeight: Math.min(planCol.implicitHeight + 18, 250)
            radius: Theme.radius
            color: Theme.bg
            border.width: 1; border.color: Theme.success

            ScrollView {
                anchors.fill: parent; anchors.margins: 9; clip: true
                Column {
                    id: planCol; width: parent.width; spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                            text: String(root.validatedPlan && root.validatedPlan.title || "Apply Plan")
                            color: Theme.success; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true
                        }
                        Text { text: "Rollback bundle"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                    }

                    Repeater {
                        model: (root.validatedPlan && ((root.validatedPlan.changes) && typeof (root.validatedPlan.changes).length === "number" && typeof (root.validatedPlan.changes) !== "string")) ? root.validatedPlan.changes : []
                        Rectangle {
                            id: chRow
                            required property var modelData
                            required property int index
                            readonly property bool checked: Boolean(root.selectedChangeIndices[index])
                            width: planCol.width; implicitHeight: chInner.implicitHeight + 10; radius: Theme.radiusSm
                            color: Theme.darkBg; border.width: 1; border.color: checked ? Theme.success : Theme.border

                            RowLayout {
                                id: chInner
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5; spacing: 8
                                Rectangle {
                                    width: 15; height: 15; radius: 2
                                    color: chRow.checked ? Theme.success : Theme.darkerBg
                                    border.width: 1; border.color: chRow.checked ? Theme.success : Theme.borderStrong
                                    Text { visible: chRow.checked; anchors.centerIn: parent; text: "\u{F012C}"; color: Theme.darkerBg; font.family: Theme.monoFamily; font.pixelSize: 10 }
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
                                    Layout.fillWidth: true; spacing: 1
                                    Text {
                                        width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                        text: String(chRow.modelData.configName || chRow.modelData.configId) + " · " + String(chRow.modelData.label || chRow.modelData.key)
                                        color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true
                                    }
                                    Text {
                                        width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                        text: String(chRow.modelData.currentValue) + " -> " + String(chRow.modelData.proposedValue)
                                        color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11
                                    }
                                    Text {
                                        visible: String(chRow.modelData.reason || "") !== ""
                                        width: parent.width; textFormat: Text.PlainText; wrapMode: Text.WordWrap
                                        text: String(chRow.modelData.reason || "")
                                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        width: parent.width; spacing: 6
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: disT.implicitWidth + 14; implicitHeight: 26; radius: Theme.radiusSm
                            color: Theme.lighterBg; border.width: 1; border.color: Theme.border
                            Text { id: disT; anchors.centerIn: parent; text: "Dismiss"; color: Theme.fgSecondary; font.family: Theme.fontFamily; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.validatedPlan = null }
                        }
                        Rectangle {
                            implicitWidth: apT.implicitWidth + 16; implicitHeight: 26; radius: Theme.radiusSm
                            color: Theme.success
                            Text { id: apT; anchors.centerIn: parent; text: "Apply Bundle"; color: Theme.darkerBg; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var chosen = []
                                    var list = root.validatedPlan.changes || []
                                    for (var i = 0; i < list.length; i++) if (root.selectedChangeIndices[i]) chosen.push(list[i])
                                    if (chosen.length > 0) {
                                        root.applyPlanRequested(String(root.validatedPlan.title || "Agent Plan"), chosen)
                                        root.validatedPlan = null
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Error strip
        Rectangle {
            visible: Agent.errorText !== ""
            Layout.fillWidth: true; Layout.margins: 10; Layout.topMargin: 0
            implicitHeight: errTxt.implicitHeight + 12; radius: Theme.radiusSm
            color: Theme.withAlpha(Theme.danger, 0.14)
            border.width: 1; border.color: Theme.danger
            Text {
                id: errTxt; anchors.fill: parent; anchors.margins: 6
                textFormat: Text.PlainText; wrapMode: Text.WordWrap
                text: Agent.errorText; color: Theme.danger; font.family: Theme.fontFamily; font.pixelSize: 11
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Direct Prompt Input
        RowLayout {
            Layout.fillWidth: true; Layout.margins: 8; spacing: 6

            TextField {
                id: promptField
                Layout.fillWidth: true; implicitHeight: 32
                placeholderText: Agent.busy ? (Agent.activeAgentName + " running…") : "Find or change any setting…"
                placeholderTextColor: Theme.fgMuted
                color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12
                enabled: !Agent.busy
                background: Rectangle {
                    radius: Theme.radiusSm; color: Theme.darkerBg
                    border.width: 1; border.color: promptField.activeFocus ? Theme.accent : Theme.border
                }
                onAccepted: {
                    if (text.trim() !== "") { root.locateSubmitted(text.trim()); text = "" }
                }
            }

            Rectangle {
                implicitWidth: sendT.implicitWidth + 16; implicitHeight: 32; radius: Theme.radiusSm
                color: Agent.busy ? Theme.danger : Theme.accent
                Text { id: sendT; anchors.centerIn: parent; text: Agent.busy ? "Stop" : "Run"; color: Agent.busy ? Theme.darkerBg : Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (Agent.busy) Agent.cancel()
                        else if (promptField.text.trim() !== "") { root.locateSubmitted(promptField.text.trim()); promptField.text = "" }
                    }
                }
            }
        }
    }
}
