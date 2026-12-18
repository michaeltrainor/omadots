import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: root

    property var candidates: []
    property bool loaded: false
    property bool busy: false

    signal refreshRequested()
    signal quickAddRequested(string path, string name, string format, string reloadCmd)
    signal agentCurateRequested(string path, string name)

    clip: true
    contentWidth: availableWidth

    Column {
        width: Math.min(root.availableWidth - 56, 860)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 20
        bottomPadding: 40

        RowLayout {
            width: parent.width
            Column {
                Layout.fillWidth: true; spacing: 3
                Text { text: "Discover Apps & Dotfiles"; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 18; font.bold: true }
                Text {
                    text: "Scans ~/.config safely (excluding secrets, tokens & caches). Register directly or let an Omarchy Agent author curated controls."
                    color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width
                }
            }
            Rectangle {
                implicitWidth: scnT.implicitWidth + 18; implicitHeight: 30; radius: Theme.radiusSm
                color: Theme.accent
                Text { id: scnT; anchors.centerIn: parent; text: "Rescan"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                MouseArea { anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }
        }

        // Manual Register Strip
        Column {
            width: parent.width; spacing: 6
            Text { text: "REGISTER CUSTOM CONFIG"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }

            Rectangle {
                width: parent.width; implicitHeight: manCol.implicitHeight + 20
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.border

                Column {
                    id: manCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        width: parent.width; spacing: 6
                        TextField {
                            id: pathInput; Layout.fillWidth: true; implicitHeight: 30
                            placeholderText: "~/.config/myapp/config.toml"
                            placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 12
                            background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: pathInput.activeFocus ? Theme.accent : Theme.border }
                        }
                        TextField {
                            id: nameInput; Layout.preferredWidth: 150; implicitHeight: 30
                            placeholderText: "Name"
                            placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12
                            background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: nameInput.activeFocus ? Theme.accent : Theme.border }
                        }
                        ComboBox {
                            id: fmtInput; implicitWidth: 96; implicitHeight: 30
                            model: ["auto", "toml", "kv", "space-kv", "ini", "hyprlua", "hyprconf", "tmux", "jsonc"]
                        }
                    }

                    RowLayout {
                        width: parent.width; spacing: 6
                        TextField {
                            id: reloadInput; Layout.fillWidth: true; implicitHeight: 30
                            placeholderText: "Optional reload command (e.g. pkill -SIGUSR1 myapp)"
                            placeholderTextColor: Theme.fgMuted; color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 12
                            background: Rectangle { radius: Theme.radiusSm; color: Theme.darkerBg; border.width: 1; border.color: reloadInput.activeFocus ? Theme.accent : Theme.border }
                        }
                        Rectangle {
                            implicitWidth: addBtnT.implicitWidth + 18; implicitHeight: 30; radius: Theme.radiusSm
                            color: pathInput.text.trim() !== "" ? Theme.accent : Theme.lighterBg
                            Text { id: addBtnT; anchors.centerIn: parent; text: "Add"; color: pathInput.text.trim() !== "" ? Theme.onAccent : Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; enabled: !root.busy && pathInput.text.trim() !== ""; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.quickAddRequested(pathInput.text.trim(), nameInput.text.trim(), fmtInput.currentText, reloadInput.text.trim())
                                    pathInput.text = ""; nameInput.text = ""; reloadInput.text = ""
                                }
                            }
                        }
                    }
                }
            }
        }

        // Discovered List
        Column {
            width: parent.width; spacing: 6
            Text { text: "DISCOVERED UNREGISTERED (" + root.candidates.length + ")"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }

            Text {
                visible: root.loaded && root.candidates.length === 0
                text: "No unregistered parseable dotfiles found in ~/.config."
                color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12
            }

            Rectangle {
                visible: root.candidates.length > 0
                width: parent.width; implicitHeight: candListCol.implicitHeight
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.border

                Column {
                    id: candListCol; width: parent.width
                    Repeater {
                        model: root.candidates
                        Item {
                            id: cCard
                            required property var modelData
                            required property int index
                            width: candListCol.width; implicitHeight: cRow.implicitHeight + 20

                            RowLayout {
                                id: cRow
                                anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10

                                Column {
                                    Layout.fillWidth: true; spacing: 2
                                    Row {
                                        spacing: 8
                                        Text { textFormat: Text.PlainText; text: String(cCard.modelData.name || ""); color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true }
                                        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: "[" + String(cCard.modelData.format || "auto").toUpperCase() + "]"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10 }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                                        text: String(cCard.modelData.displayPath || "") + "  ·  " + Number(cCard.modelData.settingCount || 0) + " keys"
                                        color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                                    }
                                }

                                Rectangle {
                                    implicitWidth: gcT.implicitWidth + 14; implicitHeight: 26; radius: Theme.radiusSm
                                    color: Theme.accent
                                    Text { id: gcT; anchors.centerIn: parent; text: "Curate with Agent"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.agentCurateRequested(String(cCard.modelData.path || ""), String(cCard.modelData.name || "")) }
                                }

                                Rectangle {
                                    implicitWidth: qaT.implicitWidth + 14; implicitHeight: 26; radius: Theme.radiusSm
                                    color: Theme.lighterBg; border.width: 1; border.color: Theme.border
                                    Text { id: qaT; anchors.centerIn: parent; text: "+ Add"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.quickAddRequested(String(cCard.modelData.path || ""), String(cCard.modelData.name || ""), String(cCard.modelData.format || "auto"), "") }
                                }
                            }

                            Rectangle {
                                visible: cCard.index < (root.candidates.length - 1)
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.leftMargin: 12; anchors.rightMargin: 12; height: 1; color: Theme.border
                            }
                        }
                    }
                }
            }
        }
    }
}
