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
        width: root.availableWidth - 48
        x: 24
        y: 22
        spacing: 16
        bottomPadding: 36

        RowLayout {
            width: parent.width
            Column {
                Layout.fillWidth: true
                spacing: 3
                Text { text: "Discover Apps & Dotfiles"; color: Theme.fg; font.pixelSize: 20; font.bold: true }
                Text {
                    text: "Safely scans ~/.config (skipping secrets, tokens & caches). Add directly or let your Omarchy Agent generate curated visual controls."
                    color: Theme.fgMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width
                }
            }
            Rectangle {
                implicitWidth: scnT.implicitWidth + 20; implicitHeight: 34; radius: 8
                color: Theme.accent
                Text { id: scnT; anchors.centerIn: parent; text: "Rescan Local Configs"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                MouseArea { anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }
        }

        // Manual Add Card
        Rectangle {
            width: parent.width
            implicitHeight: manCol.implicitHeight + 24
            radius: 12; color: Theme.surface; border.width: 1; border.color: Theme.border

            Column {
                id: manCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                spacing: 10

                Text { text: "Register Any Custom Config File"; color: Theme.fg; font.pixelSize: 14; font.bold: true }

                RowLayout {
                    width: parent.width; spacing: 8
                    TextField {
                        id: pathInput; Layout.fillWidth: true; implicitHeight: 34
                        placeholderText: "~/.config/myapp/config.toml"
                        placeholderTextColor: Theme.fgMuted; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                        background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                    }
                    TextField {
                        id: nameInput; Layout.preferredWidth: 160; implicitHeight: 34
                        placeholderText: "Display name"
                        placeholderTextColor: Theme.fgMuted; color: Theme.fg; font.pixelSize: 12
                        background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                    }
                    ComboBox {
                        id: fmtInput; implicitWidth: 110; implicitHeight: 34
                        model: ["auto", "toml", "kv", "space-kv", "ini", "hyprlua", "hyprconf", "tmux", "jsonc"]
                    }
                }

                RowLayout {
                    width: parent.width; spacing: 8
                    TextField {
                        id: reloadInput; Layout.fillWidth: true; implicitHeight: 34
                        placeholderText: "Optional reload command (e.g. pkill -SIGUSR1 myapp)"
                        placeholderTextColor: Theme.fgMuted; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                        background: Rectangle { radius: 8; color: Theme.bg; border.width: 1; border.color: Theme.border }
                    }
                    Rectangle {
                        implicitWidth: addBtnT.implicitWidth + 22; implicitHeight: 34; radius: 8
                        color: pathInput.text.trim() !== "" ? Theme.accent : Theme.borderStrong
                        Text { id: addBtnT; anchors.centerIn: parent; text: "Add Config"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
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

        // Discovered Unregistered Candidates
        Text {
            text: "Discovered Unregistered Configs (" + root.candidates.length + ")"
            color: Theme.fg; font.pixelSize: 15; font.bold: true
        }

        Text {
            visible: root.loaded && root.candidates.length === 0
            text: "Everything parseable in ~/.config is already managed, or add any file manually above."
            color: Theme.fgMuted; font.pixelSize: 12
        }

        Repeater {
            model: root.candidates

            Rectangle {
                id: cCard
                required property var modelData
                width: parent.width
                implicitHeight: cRow.implicitHeight + 22
                radius: 11; color: Theme.surface; border.width: 1; border.color: Theme.border

                RowLayout {
                    id: cRow
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 12

                    Column {
                        Layout.fillWidth: true; spacing: 3
                        Row {
                            spacing: 8
                            Text { textFormat: Text.PlainText; text: String(cCard.modelData.name || ""); color: Theme.fg; font.pixelSize: 14; font.bold: true }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitWidth: fBadge.implicitWidth + 10; implicitHeight: 18; radius: 9
                                color: Theme.withAlpha(Theme.accent, 0.16)
                                Text { id: fBadge; anchors.centerIn: parent; text: String(cCard.modelData.format || "auto").toUpperCase(); color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 10 }
                            }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                            text: String(cCard.modelData.displayPath || "") + "  ·  " + Number(cCard.modelData.settingCount || 0) + " keys detected"
                            color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        implicitWidth: gcT.implicitWidth + 18; implicitHeight: 30; radius: 8
                        color: Theme.withAlpha(Theme.accentSecondary, 0.16)
                        border.width: 1; border.color: Theme.withAlpha(Theme.accentSecondary, 0.5)
                        Text { id: gcT; anchors.centerIn: parent; text: "✨ Curate with Agent"; color: Theme.accentSecondary; font.pixelSize: 11; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.agentCurateRequested(String(cCard.modelData.path || ""), String(cCard.modelData.name || ""))
                        }
                    }

                    Rectangle {
                        implicitWidth: qaT.implicitWidth + 16; implicitHeight: 30; radius: 8
                        color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                        Text { id: qaT; anchors.centerIn: parent; text: "+ Quick Add"; color: Theme.fg; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.quickAddRequested(String(cCard.modelData.path || ""), String(cCard.modelData.name || ""), String(cCard.modelData.format || "auto"), "")
                        }
                    }
                }
            }
        }
    }
}
