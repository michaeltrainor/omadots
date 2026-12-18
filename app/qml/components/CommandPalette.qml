import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Global Ctrl+K Command & Cross-App Settings Search Palette with instant Grok handoff.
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
    color: Qt.rgba(0, 0, 0, 0.56)

    onOpenChanged: {
        if (open) {
            cursor = 0
            searchBox.text = query
            searchBox.forceActiveFocus()
            searchRequested(query)
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closed()
    }

    Rectangle {
        width: Math.min(parent.width - 80, 660)
        height: Math.min(parent.height - 120, 520)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 64
        radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.borderStrong
        clip: true

        MouseArea { anchors.fill: parent } // block click-through

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top search bar
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 14
                spacing: 10

                Text {
                    text: "\u{F0349}" // md-magnify
                    color: Theme.accent
                    font.family: Theme.monoFamily
                    font.pixelSize: 18
                }

                TextField {
                    id: searchBox
                    Layout.fillWidth: true
                    placeholderText: "Search every Omarchy setting, app config, or maintenance action…"
                    placeholderTextColor: Theme.fgMuted
                    color: Theme.fg
                    font.pixelSize: 15
                    background: Item {}
                    onTextEdited: {
                        root.query = text
                        root.cursor = 0
                        debounceTimer.restart()
                    }
                    Keys.onEscapePressed: root.closed()
                    Keys.onDownPressed: {
                        if (root.results.length > 0) root.cursor = (root.cursor + 1) % root.results.length
                    }
                    Keys.onUpPressed: {
                        if (root.results.length > 0) root.cursor = (root.cursor - 1 + root.results.length) % root.results.length
                    }
                    Keys.onReturnPressed: {
                        if (root.results.length > 0 && root.cursor < root.results.length) {
                            root.activateResult(root.results[root.cursor])
                        } else if (text.trim() !== "") {
                            root.askAgentRequested(text.trim())
                            root.closed()
                        }
                    }
                }

                Rectangle {
                    implicitWidth: escTxt.implicitWidth + 12
                    implicitHeight: 22
                    radius: 5
                    color: Theme.surfaceElevated
                    border.width: 1; border.color: Theme.border
                    Text { id: escTxt; anchors.centerIn: parent; text: "ESC"; color: Theme.fgMuted; font.pixelSize: 10; font.family: Theme.monoFamily }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

            // Ask Grok banner whenever user typed a query
            Rectangle {
                visible: root.query.trim() !== ""
                Layout.fillWidth: true
                Layout.margins: 10
                Layout.bottomMargin: 4
                height: 40
                radius: 9
                color: grokRowMa.containsMouse ? Theme.withAlpha(Theme.accentSecondary, 0.20) : Theme.withAlpha(Theme.accentSecondary, 0.11)
                border.width: 1
                border.color: Theme.withAlpha(Theme.accentSecondary, 0.40)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Text { text: "\u{F0674}"; color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 15 }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        text: "Ask Omarchy Agent: \"" + root.query.trim() + "\""
                        color: Theme.fg
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Text { text: "AI Finder & Advisor →"; color: Theme.accentSecondary; font.pixelSize: 11 }
                }
                MouseArea {
                    id: grokRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.askAgentRequested(root.query.trim())
                        root.closed()
                    }
                }
            }

            // Results list
            ListView {
                id: resList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 10
                spacing: 4
                clip: true
                model: root.results

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: resList.width
                    height: 50
                    radius: 9
                    color: (root.cursor === index || rowMa.containsMouse) ? Theme.surfaceElevated : "transparent"
                    border.width: root.cursor === index ? 1 : 0
                    border.color: Theme.accent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        AppBrandIcon {
                            tileSize: 30
                            iconSource: String(row.modelData.iconSource || "")
                            iconGlyph: String(row.modelData.icon || "\u{F062E}")
                            brandColor: Theme.parseColorOr(String(row.modelData.brandColor || ""), Theme.accent)
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: String(row.modelData.title || "")
                                color: Theme.fg
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Text {
                                width: parent.width
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: String(row.modelData.subtitle || "")
                                color: Theme.fgMuted
                                font.pixelSize: 11
                            }
                        }

                        Rectangle {
                            implicitWidth: kindTxt.implicitWidth + 12
                            implicitHeight: 20
                            radius: 10
                            color: Theme.surfaceHover
                            Text {
                                id: kindTxt
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: row.modelData.kind === "action" ? "ACTION"
                                    : (row.modelData.kind === "config" ? "MODULE" : "SETTING")
                                color: Theme.fgMuted
                                font.pixelSize: 10
                                font.family: Theme.monoFamily
                            }
                        }
                    }

                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.cursor = row.index
                        onClicked: root.activateResult(row.modelData)
                    }
                }
            }
        }
    }

    Timer {
        id: debounceTimer
        interval: 120
        repeat: false
        onTriggered: root.searchRequested(root.query)
    }

    function activateResult(item) {
        if (!item) return
        if (item.kind === "action") {
            root.actionTriggered(item)
        } else if (item.kind === "config") {
            root.configSelected(String(item.configId || ""), "")
        } else if (item.kind === "setting") {
            root.configSelected(String(item.configId || ""), String(item.key || ""))
        }
        root.closed()
    }
}
