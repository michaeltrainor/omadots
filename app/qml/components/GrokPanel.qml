import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Built-in Grok AI Assistant slide-over panel:
// - Natural-language setting finder with clickable Jump pills
// - One-click Hardware + Config Performance & Efficiency Audit
// - Safe validated Apply Plan checklist with atomic Bundle creation
// - Privacy Payload Inspector & API Key / Model settings drawer
Rectangle {
    id: root

    property var aiConfig: ({ baseUrl: "https://api.x.ai/v1", model: "grok-4-fast", hasApiKey: false, availableModels: [] })
    property var validatedPlan: null // { title, changes: [...], errors: [...] }
    property var selectedChangeIndices: ({})
    property bool settingsOpen: false
    property bool payloadPreviewOpen: false
    property string activeContextLabel: "All Omarchy & Apps"

    signal askSubmitted(string prompt)
    signal auditRequested()
    signal applyPlanRequested(string title, var changes)
    signal jumpToSetting(string configId, string key)
    signal saveAiConfigRequested(string apiKey, string baseUrl, string model)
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
                            text: "Grok Assistant"
                            color: Theme.fg
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: modelTag.implicitWidth + 10
                            implicitHeight: 18
                            radius: 9
                            color: Theme.withAlpha(Grok.hasApiKey ? Theme.success : Theme.warning, 0.18)
                            Text {
                                id: modelTag
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: Grok.hasApiKey ? Grok.model : "Setup Key"
                                color: Grok.hasApiKey ? Theme.success : Theme.warning
                                font.pixelSize: 10
                                font.family: Theme.monoFamily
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

                // Payload Privacy Inspector toggle
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: root.payloadPreviewOpen ? Theme.withAlpha(Theme.accent, 0.22) : (eyeMa.containsMouse ? Theme.surfaceHover : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0208}"; color: root.payloadPreviewOpen ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                    ToolTip.visible: eyeMa.containsMouse
                    ToolTip.text: "Inspect redacted context sent to Grok"
                    MouseArea { id: eyeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.payloadPreviewOpen = !root.payloadPreviewOpen }
                }

                // Grok API Settings toggle
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: root.settingsOpen ? Theme.withAlpha(Theme.accent, 0.22) : (gearMa.containsMouse ? Theme.surfaceHover : "transparent")
                    Text { anchors.centerIn: parent; text: "\u{F0493}"; color: root.settingsOpen ? Theme.accent : Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 14 }
                    ToolTip.visible: gearMa.containsMouse
                    ToolTip.text: "Grok API Key & Model Settings"
                    MouseArea { id: gearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.settingsOpen = !root.settingsOpen }
                }

                // Clear chat
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: clrMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: "\u{F01B4}"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    ToolTip.visible: clrMa.containsMouse
                    ToolTip.text: "Clear conversation"
                    MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Grok.clearConversation(); root.validatedPlan = null } }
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

        // Inline API Key & Endpoint Settings Drawer
        Rectangle {
            visible: root.settingsOpen || !Grok.hasApiKey
            Layout.fillWidth: true
            implicitHeight: aiCfgCol.implicitHeight + 24
            color: Theme.bg

            Column {
                id: aiCfgCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                Text {
                    text: Grok.hasApiKey ? "Grok / xAI Configuration" : "Connect xAI Grok (or Local OpenAI Endpoint)"
                    color: Theme.fg
                    font.pixelSize: 12
                    font.bold: true
                }

                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Stored privately in ~/.config/omarchy/omadots-ai.json (0600) or via XAI_API_KEY. PII & secrets are redacted before sending."
                    color: Theme.fgMuted
                    font.pixelSize: 11
                }

                TextField {
                    id: apiKeyInput
                    width: parent.width
                    implicitHeight: 32
                    echoMode: TextInput.Password
                    placeholderText: Grok.hasApiKey ? "•••••••• (leave blank to keep current key)" : "xai-... API key"
                    placeholderTextColor: Theme.fgMuted
                    color: Theme.fg
                    font.family: Theme.monoFamily
                    font.pixelSize: 12
                    background: Rectangle { radius: 7; color: Theme.surface; border.width: 1; border.color: apiKeyInput.activeFocus ? Theme.accent : Theme.border }
                }

                RowLayout {
                    width: parent.width
                    spacing: 6
                    TextField {
                        id: modelInput
                        Layout.fillWidth: true
                        implicitHeight: 32
                        text: root.aiConfig.model || "grok-4-fast"
                        placeholderText: "grok-4-fast"
                        color: Theme.fg
                        font.family: Theme.monoFamily
                        font.pixelSize: 12
                        background: Rectangle { radius: 7; color: Theme.surface; border.width: 1; border.color: modelInput.activeFocus ? Theme.accent : Theme.border }
                    }
                    TextField {
                        id: baseUrlInput
                        Layout.fillWidth: true
                        implicitHeight: 32
                        text: root.aiConfig.baseUrl || "https://api.x.ai/v1"
                        placeholderText: "https://api.x.ai/v1"
                        color: Theme.fg
                        font.family: Theme.monoFamily
                        font.pixelSize: 11
                        background: Rectangle { radius: 7; color: Theme.surface; border.width: 1; border.color: baseUrlInput.activeFocus ? Theme.accent : Theme.border }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: ["grok-4-fast", "grok-4", "grok-3-mini"]
                        Rectangle {
                            required property string modelData
                            implicitWidth: mLbl.implicitWidth + 12
                            implicitHeight: 22
                            radius: 6
                            color: modelInput.text === modelData ? Theme.withAlpha(Theme.accent, 0.22) : Theme.surfaceElevated
                            border.width: 1
                            border.color: modelInput.text === modelData ? Theme.accent : Theme.border
                            Text { id: mLbl; anchors.centerIn: parent; text: modelData; color: Theme.fgMuted; font.pixelSize: 10; font.family: Theme.monoFamily }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelInput.text = modelData }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: svAiTxt.implicitWidth + 18
                        implicitHeight: 28
                        radius: 7
                        color: Theme.accent
                        Text { id: svAiTxt; anchors.centerIn: parent; text: "Save"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.saveAiConfigRequested(apiKeyInput.text, baseUrlInput.text, modelInput.text)
                                apiKeyInput.text = ""
                                root.settingsOpen = false
                            }
                        }
                    }
                }
            }
        }

        // Payload Privacy Preview Drawer
        Rectangle {
            visible: root.payloadPreviewOpen
            Layout.fillWidth: true
            height: 160
            color: Theme.bg
            border.width: 1
            border.color: Theme.border

            ScrollView {
                anchors.fill: parent
                anchors.margins: 8
                TextArea {
                    readOnly: true
                    text: Grok.lastPayloadPreview !== "" ? Grok.lastPayloadPreview : "No context sent to Grok yet. Run a query or audit to inspect the redacted JSON payload."
                    color: Theme.fgMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: 10
                    wrapMode: TextArea.WrapAnywhere
                    background: Item {}
                }
            }
        }

        // Quick-Action Starter Prompts
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: quickRow.implicitHeight + 16
            color: Theme.surface

            Flow {
                id: quickRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 6

                Rectangle {
                    implicitWidth: audTxt.implicitWidth + 18
                    implicitHeight: 28
                    radius: 14
                    color: Theme.withAlpha(Theme.accentSecondary, 0.18)
                    border.width: 1; border.color: Theme.withAlpha(Theme.accentSecondary, 0.5)
                    Text { id: audTxt; anchors.centerIn: parent; text: "⚡ Optimize Performance"; color: Theme.accentSecondary; font.pixelSize: 11; font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: !Grok.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.auditRequested() }
                }

                Repeater {
                    model: [
                        { label: "Find font settings", prompt: "Where can I adjust fonts and text scaling across Omarchy and my terminals?" },
                        { label: "Lower latency", prompt: "Suggest the best low-latency and snappier responsiveness settings for Hyprland, terminals, and tmux." },
                        { label: "Battery & quiet", prompt: "Recommend settings to reduce GPU/CPU power draw, heat, and fan noise." }
                    ]
                    Rectangle {
                        required property var modelData
                        implicitWidth: qTxt.implicitWidth + 16
                        implicitHeight: 28
                        radius: 14
                        color: qMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                        border.width: 1; border.color: Theme.border
                        Text { id: qTxt; anchors.centerIn: parent; text: modelData.label; color: Theme.fgMuted; font.pixelSize: 11 }
                        MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; enabled: !Grok.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.askSubmitted(modelData.prompt) }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Chat Transcript + Validated Apply Plan Card
        ListView {
            id: chatList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 10
            clip: true
            model: Grok.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)

            header: Item {
                visible: Grok.messages.length === 0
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
                        text: "Ask Grok to locate any Omarchy or app setting, explain trade-offs, or build a one-click optimization plan."
                        color: Theme.fgMuted
                        font.pixelSize: 12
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
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        width: parent.width
                        Text {
                            text: bubble.isUser ? "You" : "Grok"
                            color: bubble.isUser ? Theme.accent : Theme.accentSecondary
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: String(bubble.modelData.time || "")
                            color: Theme.fgMuted
                            font.pixelSize: 10
                            font.family: Theme.monoFamily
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

                    // Clickable Jump-to-Setting pills returned by Grok
                    Flow {
                        visible: Array.isArray(bubble.modelData.links) && bubble.modelData.links.length > 0
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Array.isArray(bubble.modelData.links) ? bubble.modelData.links : []
                            Rectangle {
                                required property var modelData
                                implicitWidth: lnkTxt.implicitWidth + 16
                                implicitHeight: 24
                                radius: 12
                                color: Theme.withAlpha(Theme.accent, 0.16)
                                border.width: 1; border.color: Theme.withAlpha(Theme.accent, 0.45)
                                Text {
                                    id: lnkTxt
                                    anchors.centerIn: parent
                                    textFormat: Text.PlainText
                                    text: "↗ " + String(modelData.label || modelData.key || modelData.configId)
                                    color: Theme.accent
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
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
            border.width: 1
            border.color: Theme.withAlpha(Theme.success, 0.45)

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
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: "Validated Apply Plan: " + String(root.validatedPlan && root.validatedPlan.title || "Grok Recommendations")
                            color: Theme.success
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            text: "Auto-backed up"
                            color: Theme.fgMuted
                            font.pixelSize: 10
                        }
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
                            radius: 8
                            color: Theme.surface
                            border.width: 1
                            border.color: checked ? Theme.withAlpha(Theme.success, 0.5) : Theme.border

                            RowLayout {
                                id: chInner
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                spacing: 8

                                Rectangle {
                                    width: 18; height: 18; radius: 5
                                    color: chRow.checked ? Theme.success : Theme.bg
                                    border.width: 1; border.color: chRow.checked ? Theme.success : Theme.borderStrong
                                    Text {
                                        visible: chRow.checked
                                        anchors.centerIn: parent
                                        text: "✓"
                                        color: Theme.bg
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var next = Object.assign({}, root.selectedChangeIndices)
                                            next[chRow.index] = !chRow.checked
                                            root.selectedChangeIndices = next
                                        }
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        text: String(chRow.modelData.configName || chRow.modelData.configId) + " · " + String(chRow.modelData.label || chRow.modelData.key)
                                        color: Theme.fg
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        text: String(chRow.modelData.currentValue) + "  →  " + String(chRow.modelData.proposedValue)
                                        color: Theme.accentSecondary
                                        font.family: Theme.monoFamily
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        visible: String(chRow.modelData.reason || "") !== ""
                                        width: parent.width
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        text: String(chRow.modelData.reason || "")
                                        color: Theme.fgMuted
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        width: parent.width
                        spacing: 8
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
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var chosen = []
                                    var list = root.validatedPlan.changes || []
                                    for (var i = 0; i < list.length; i++) {
                                        if (root.selectedChangeIndices[i]) chosen.push(list[i])
                                    }
                                    if (chosen.length > 0) {
                                        root.applyPlanRequested(String(root.validatedPlan.title || "Grok Optimization"), chosen)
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
            visible: Grok.errorText !== ""
            Layout.fillWidth: true
            Layout.margins: 10
            Layout.topMargin: 0
            implicitHeight: errTxt.implicitHeight + 14
            radius: 8
            color: Theme.withAlpha(Theme.danger, 0.14)
            border.width: 1; border.color: Theme.withAlpha(Theme.danger, 0.45)
            Text {
                id: errTxt
                anchors.fill: parent
                anchors.margins: 7
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                text: Grok.errorText
                color: Theme.danger
                font.pixelSize: 11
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
                placeholderText: Grok.busy ? "Grok is thinking…" : "Ask Grok to find or optimize settings…"
                placeholderTextColor: Theme.fgMuted
                color: Theme.fg
                font.pixelSize: 13
                enabled: !Grok.busy
                background: Rectangle {
                    radius: 9
                    color: Theme.bg
                    border.width: 1
                    border.color: promptField.activeFocus ? Theme.accentSecondary : Theme.border
                }
                onAccepted: {
                    if (text.trim() !== "") {
                        root.askSubmitted(text.trim())
                        text = ""
                    }
                }
            }

            Rectangle {
                implicitWidth: sendTxt.implicitWidth + 20
                implicitHeight: 38
                radius: 9
                color: Grok.busy ? Theme.danger : Theme.accentSecondary
                Text {
                    id: sendTxt
                    anchors.centerIn: parent
                    text: Grok.busy ? "Stop" : "Ask"
                    color: Theme.bg
                    font.pixelSize: 12
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (Grok.busy) {
                            Grok.cancel()
                        } else if (promptField.text.trim() !== "") {
                            root.askSubmitted(promptField.text.trim())
                            promptField.text = ""
                        }
                    }
                }
            }
        }
    }
}
