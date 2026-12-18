import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: root

    property var updatesData: null
    signal refreshRequested()
    signal runActionRequested(string label, var argv)

    clip: true
    contentWidth: availableWidth

    Column {
        width: root.availableWidth - 48
        x: 24
        y: 22
        spacing: 16
        bottomPadding: 36

        // Header
        RowLayout {
            width: parent.width
            spacing: 12

            Column {
                Layout.fillWidth: true
                spacing: 3
                Text { text: "Updates, Snapshots & Maintenance"; color: Theme.fg; font.pixelSize: 20; font.bold: true }
                Text {
                    textFormat: Text.PlainText
                    text: {
                        var v = String(root.updatesData && root.updatesData.version || "Omarchy")
                        var ch = String(root.updatesData && root.updatesData.channel || "stable")
                        var last = String(root.updatesData && root.updatesData.lastPackageUpgrade || "")
                        return "Version: " + v + "  ·  Channel: " + ch + (last !== "" ? ("  ·  Last package sync: " + last) : "")
                    }
                    color: Theme.fgMuted; font.pixelSize: 12
                }
            }

            Rectangle {
                implicitWidth: chkT.implicitWidth + 20; implicitHeight: 34; radius: 8
                color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                Text { id: chkT; anchors.centerIn: parent; text: "Check Again"; color: Theme.fg; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }

            Rectangle {
                implicitWidth: runUpT.implicitWidth + 24; implicitHeight: 34; radius: 8
                color: Runner.running ? Theme.borderStrong : Theme.accentSecondary
                Text { id: runUpT; anchors.centerIn: parent; text: Runner.running ? "Running…" : "Update Omarchy Now"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent; enabled: !Runner.running; cursorShape: Qt.PointingHandCursor
                    onClicked: root.runActionRequested("Update Omarchy & System Packages", ["omarchy", "update", "-y"])
                }
            }
        }

        // Live Streaming Console (shown when an action has been run)
        Rectangle {
            visible: Runner.running || Runner.outputText !== ""
            width: parent.width
            height: 240
            radius: 12
            color: "#070B12"
            border.width: 1
            border.color: Runner.running ? Theme.accentSecondary : Theme.borderStrong

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        width: 8; height: 8; radius: 4
                        color: Runner.running ? Theme.accentSecondary : (Runner.lastExitCode === 0 ? Theme.success : Theme.danger)
                    }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        text: Runner.activeLabel !== "" ? (Runner.activeLabel + "  —  " + Runner.activeCommand) : "Console Output"
                        color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                    }
                    Rectangle {
                        visible: Runner.running
                        implicitWidth: stpT.implicitWidth + 14; implicitHeight: 24; radius: 6
                        color: Theme.danger
                        Text { id: stpT; anchors.centerIn: parent; text: "Cancel"; color: Theme.bg; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Runner.cancel() }
                    }
                    Rectangle {
                        visible: !Runner.running
                        implicitWidth: clT.implicitWidth + 14; implicitHeight: 24; radius: 6
                        color: Theme.surfaceElevated
                        Text { id: clT; anchors.centerIn: parent; text: "Clear"; color: Theme.fgMuted; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Runner.clearOutput() }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        readOnly: true
                        selectByMouse: true
                        text: Runner.outputText
                        color: "#D1E3FA"
                        font.family: Theme.monoFamily
                        font.pixelSize: 11
                        wrapMode: TextArea.WrapAnywhere
                        background: Item {}
                        onTextChanged: cursorPosition = length
                    }
                }
            }
        }

        // Maintenance & Service Actions Grid
        Text { text: "Maintenance & Service Controls"; color: Theme.fg; font.pixelSize: 15; font.bold: true }

        GridLayout {
            width: parent.width
            columns: width > 780 ? 3 : (width > 480 ? 2 : 1)
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: (root.updatesData && Array.isArray(root.updatesData.actions)) ? root.updatesData.actions : []

                Rectangle {
                    id: actCard
                    required property var modelData
                    readonly property color actColor: Theme.parseColorOr(String(modelData.accent || ""), Theme.accent)
                    Layout.fillWidth: true
                    implicitHeight: actCol.implicitHeight + 24
                    radius: 11
                    color: actMa.containsMouse ? Theme.surfaceElevated : Theme.surface
                    border.width: 1
                    border.color: actMa.containsMouse ? Theme.withAlpha(actColor, 0.55) : Theme.border

                    Column {
                        id: actCol
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                        spacing: 6

                        RowLayout {
                            width: parent.width
                            spacing: 8
                            Text {
                                text: String(actCard.modelData.icon || "\u{F0493}")
                                color: actCard.actColor
                                font.family: Theme.monoFamily; font.pixelSize: 16
                            }
                            Text {
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: String(actCard.modelData.label || "")
                                color: Theme.fg; font.pixelSize: 13; font.bold: true
                            }
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                            text: String(actCard.modelData.description || "")
                            color: Theme.fgMuted; font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: actMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !Runner.running
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runActionRequested(String(actCard.modelData.label || ""), actCard.modelData.argv || [])
                    }
                }
            }
        }

        // System Snapshots
        Column {
            visible: root.updatesData && Array.isArray(root.updatesData.snapshots) && root.updatesData.snapshots.length > 0
            width: parent.width
            spacing: 8

            Text { text: "Recent Bootable Snapshots"; color: Theme.fg; font.pixelSize: 15; font.bold: true }

            Rectangle {
                width: parent.width
                implicitHeight: snapCol.implicitHeight + 20
                radius: 11; color: Theme.surface; border.width: 1; border.color: Theme.border
                Column {
                    id: snapCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 4
                    Repeater {
                        model: (root.updatesData && root.updatesData.snapshots) || []
                        Text {
                            required property string modelData
                            width: snapCol.width
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: modelData
                            color: Theme.fgMuted
                            font.family: Theme.monoFamily
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
