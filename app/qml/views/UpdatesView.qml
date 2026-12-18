import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: root

    property var updatesData: null
    signal refreshRequested()
    signal runActionRequested(string label, var argv)
    signal diagnoseLogRequested(string logText)

    clip: true
    contentWidth: availableWidth

    Column {
        width: Math.min(root.availableWidth - 56, 980)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 20
        bottomPadding: 40

        // Header
        RowLayout {
            width: parent.width
            spacing: 12

            Column {
                Layout.fillWidth: true; spacing: 3
                Text { text: "Updates & Maintenance"; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 18; font.bold: true }
                Text {
                    textFormat: Text.PlainText
                    text: {
                        var v = String(root.updatesData && root.updatesData.version || "Omarchy")
                        var ch = String(root.updatesData && root.updatesData.channel || "stable")
                        var last = String(root.updatesData && root.updatesData.lastPackageUpgrade || "")
                        return "Version " + v + "  ·  Channel " + ch + (last !== "" ? ("  ·  Last sync " + last) : "")
                    }
                    color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                }
            }

            Rectangle {
                implicitWidth: chkT.implicitWidth + 18; implicitHeight: 30; radius: Theme.radiusSm
                color: Theme.darkBg; border.width: 1; border.color: Theme.border
                Text { id: chkT; anchors.centerIn: parent; text: "Check"; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }

            Rectangle {
                implicitWidth: runUpT.implicitWidth + 20; implicitHeight: 30; radius: Theme.radiusSm
                color: Runner.running ? Theme.muted : Theme.accent
                Text { id: runUpT; anchors.centerIn: parent; text: Runner.running ? "Running…" : "Update System"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent; enabled: !Runner.running; cursorShape: Qt.PointingHandCursor
                    onClicked: root.runActionRequested("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
                }
            }
        }

        // Theme-Coupled Live Streaming Console (Theme.darkerBg + Theme.fg)
        Rectangle {
            visible: Runner.running || Runner.outputText !== ""
            width: parent.width
            height: 230
            radius: Theme.radius
            color: Theme.darkerBg
            border.width: 1
            border.color: Runner.running ? Theme.accent : (Runner.lastExitCode !== 0 ? Theme.danger : Theme.borderStrong)

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 8

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        width: 7; height: 7; radius: 3.5
                        color: Runner.running ? Theme.accent : (Runner.lastExitCode === 0 ? Theme.success : Theme.danger)
                    }
                    Text {
                        Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                        text: Runner.activeLabel !== "" ? (Runner.activeLabel + "  —  " + Runner.activeCommand) : "Console"
                        color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                    }

                    // Direct Prompt Library trigger: diagnose_command on error
                    Rectangle {
                        visible: !Runner.running && Runner.lastExitCode !== 0 && Runner.outputText !== ""
                        implicitWidth: diagT.implicitWidth + 14; implicitHeight: 22; radius: Theme.radiusSm
                        color: Theme.danger
                        Text { id: diagT; anchors.centerIn: parent; text: "Diagnose with Agent"; color: Theme.darkerBg; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.diagnoseLogRequested(Runner.outputText) }
                    }

                    Rectangle {
                        visible: Runner.running
                        implicitWidth: stpT.implicitWidth + 12; implicitHeight: 22; radius: Theme.radiusSm
                        color: Theme.danger
                        Text { id: stpT; anchors.centerIn: parent; text: "Stop"; color: Theme.darkerBg; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Runner.cancel() }
                    }
                    Text {
                        visible: !Runner.running
                        text: "Clear"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Runner.clearOutput() }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    TextArea {
                        readOnly: true; selectByMouse: true
                        text: Runner.outputText
                        color: Theme.fg
                        font.family: Theme.monoFamily; font.pixelSize: 11
                        wrapMode: TextArea.WrapAnywhere
                        background: Item {}
                        onTextChanged: cursorPosition = length
                    }
                }
            }
        }

        // Maintenance & Service Actions
        Column {
            width: parent.width; spacing: 8
            Text { text: "MAINTENANCE & SERVICE CONTROLS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }

            GridLayout {
                width: parent.width
                columns: width > 760 ? 3 : (width > 480 ? 2 : 1)
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: (root.updatesData && ((root.updatesData.actions) && typeof (root.updatesData.actions).length === "number" && typeof (root.updatesData.actions) !== "string")) ? root.updatesData.actions : []

                    Rectangle {
                        id: actCard
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: actCol.implicitHeight + 20
                        radius: Theme.radius
                        color: actMa.containsMouse ? Theme.lighterBg : Theme.darkBg
                        border.width: 1; border.color: actMa.containsMouse ? Theme.accent : Theme.border

                        Column {
                            id: actCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                            spacing: 4
                            RowLayout {
                                width: parent.width; spacing: 8
                                Text {
                                    text: String(actCard.modelData.icon || "\u{F0493}")
                                    color: actMa.containsMouse ? Theme.accent : Theme.fgSecondary
                                    font.family: Theme.monoFamily; font.pixelSize: 13
                                }
                                Text {
                                    Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                                    text: String(actCard.modelData.label || "")
                                    color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true
                                }
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                                text: String(actCard.modelData.description || "")
                                color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: actMa; anchors.fill: parent; hoverEnabled: true; enabled: !Runner.running; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runActionRequested(String(actCard.modelData.label || ""), actCard.modelData.argv || [])
                        }
                    }
                }
            }
        }

        // System Snapshots
        Column {
            visible: root.updatesData && ((root.updatesData.snapshots) && typeof (root.updatesData.snapshots).length === "number" && typeof (root.updatesData.snapshots) !== "string") && root.updatesData.snapshots.length > 0
            width: parent.width; spacing: 8
            Text { text: "BOOTABLE SNAPSHOTS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }
            Rectangle {
                width: parent.width; implicitHeight: snapCol.implicitHeight + 16
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.border
                Column {
                    id: snapCol; anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10; spacing: 3
                    Repeater {
                        model: (root.updatesData && root.updatesData.snapshots) || []
                        Text {
                            required property string modelData
                            width: snapCol.width; textFormat: Text.PlainText; elide: Text.ElideRight
                            text: modelData; color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
