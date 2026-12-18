import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Crisp, Omarchy-themed Ctrl+K Command & Settings Palette.
Rectangle {
    id: root

    property bool open: false
    property string query: ""
    property var results: []
    property int cursor: 0

    signal searchRequested(string query)
    signal configSelected(string configId, string focusKey)
    signal actionTriggered(var actionObj)
    signal askAgentRequested(string prompt)
    signal closed()

    visible: open
    anchors.fill: parent
    z: 90
    color: Theme.withAlpha(Theme.darkerBg, 0.72)

    onOpenChanged: {
        if (open) {
            cursor = 0
            searchBox.text = query
            searchBox.forceActiveFocus()
            searchRequested(query)
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.closed() }

    Rectangle {
        width: Math.min(parent.width - 64, 620)
        height: Math.min(parent.height - 100, 480)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 56
        radius: Theme.radius
        color: Theme.darkBg
        border.width: 1
        border.color: Theme.borderStrong
        clip: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 12
                spacing: 10

                Text { text: "\u{F0349}"; color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 15 }

                TextField {
                    id: searchBox
                    Layout.fillWidth: true
                    placeholderText: "Jump to any Omarchy setting, app config, or action…"
                    placeholderTextColor: Theme.fgMuted
                    color: Theme.fgBright
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    background: Item {}
                    onTextEdited: {
                        root.query = text
                        root.cursor = 0
                        debounceTimer.restart()
                    }
                    Keys.onEscapePressed: root.closed()
                    Keys.onDownPressed: { if (root.results.length > 0) root.cursor = (root.cursor + 1) % root.results.length }
                    Keys.onUpPressed: { if (root.results.length > 0) root.cursor = (root.cursor - 1 + root.results.length) % root.results.length }
                    Keys.onReturnPressed: {
                        if (root.results.length > 0 && root.cursor < root.results.length) {
                            root.activateResult(root.results[root.cursor])
                        } else if (text.trim() !== "") {
                            root.askAgentRequested(text.trim())
                            root.closed()
                        }
                    }
                }

                Text { text: "ESC"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

            // Direct Agent Task fallback row
            Rectangle {
                visible: root.query.trim() !== ""
                Layout.fillWidth: true
                height: 36
                color: agRowMa.containsMouse ? Theme.selection : Theme.bg

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                    Text { text: "\u{F0674}"; color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    Text {
                        Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                        text: "Locate with Omarchy Agent: \"" + root.query.trim() + "\""
                        color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12
                    }
                    Text { text: "Enter"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                }
                MouseArea {
                    id: agRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.askAgentRequested(root.query.trim()); root.closed() }
                }
            }

            Rectangle { visible: root.query.trim() !== ""; Layout.fillWidth: true; height: 1; color: Theme.border }

            ListView {
                id: resList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.results

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: resList.width
                    height: 44
                    color: root.cursor === index ? Theme.selection : (rowMa.containsMouse ? Theme.lighterBg : "transparent")

                    Rectangle {
                        visible: root.cursor === row.index
                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                        width: 2; color: Theme.accent
                    }

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10

                        AppBrandIcon {
                            tileSize: 24
                            active: root.cursor === row.index
                            iconSource: String(row.modelData.iconSource || "")
                            iconGlyph: String(row.modelData.icon || "\u{F062E}")
                        }

                        Column {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                text: String(row.modelData.title || "")
                                color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: root.cursor === row.index
                            }
                            Text {
                                width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight
                                text: String(row.modelData.subtitle || "")
                                color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                            }
                        }

                        Text {
                            textFormat: Text.PlainText
                            text: row.modelData.kind === "action" ? "ACTION"
                                : (row.modelData.kind === "config" ? "MODULE" : "SETTING")
                            color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.cursor = row.index
                        onClicked: root.activateResult(row.modelData)
                    }
                }
            }
        }
    }

    Timer {
        id: debounceTimer
        interval: 100; repeat: false
        onTriggered: root.searchRequested(root.query)
    }

    function activateResult(item) {
        if (!item) return
        if (item.kind === "action") root.actionTriggered(item)
        else if (item.kind === "config") root.configSelected(String(item.configId || ""), "")
        else if (item.kind === "setting") root.configSelected(String(item.configId || ""), String(item.key || ""))
        root.closed()
    }
}
