import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: root

    property var bundles: []
    property bool busy: false

    signal refreshRequested()
    signal rollbackBundleRequested(string bundleId)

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
                Layout.fillWidth: true; spacing: 3
                Text { text: "Change Bundles & Rollback History"; color: Theme.fg; font.pixelSize: 20; font.bold: true }
                Text {
                    text: "Every Omarchy Agent optimization plan and multi-setting fix is saved as an atomic snapshot bundle so you can revert everything in one click."
                    color: Theme.fgMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width
                }
            }
            Rectangle {
                implicitWidth: rfT.implicitWidth + 18; implicitHeight: 34; radius: 8
                color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                Text { id: rfT; anchors.centerIn: parent; text: "Refresh"; color: Theme.fg; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }
        }

        Rectangle {
            visible: root.bundles.length === 0
            width: parent.width
            height: 120
            radius: 12; color: Theme.surface; border.width: 1; border.color: Theme.border
            Text {
                anchors.centerIn: parent
                text: "No multi-file change bundles yet. Apply an Agent optimization plan or quick fix to see rollback bundles here."
                color: Theme.fgMuted; font.pixelSize: 13
            }
        }

        Repeater {
            model: root.bundles

            Rectangle {
                id: bCard
                required property var modelData
                readonly property bool rolled: Boolean(modelData.rolledBack)
                width: parent.width
                implicitHeight: bCol.implicitHeight + 24
                radius: 12; color: Theme.surface
                border.width: 1; border.color: rolled ? Theme.border : Theme.withAlpha(Theme.accent, 0.4)

                Column {
                    id: bCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        width: parent.width
                        spacing: 10

                        Column {
                            Layout.fillWidth: true; spacing: 2
                            Row {
                                spacing: 8
                                Text { textFormat: Text.PlainText; text: String(bCard.modelData.title || "Bundle"); color: Theme.fg; font.pixelSize: 14; font.bold: true }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: srcT.implicitWidth + 10; implicitHeight: 18; radius: 9
                                    color: Theme.withAlpha(bCard.rolled ? Theme.fgMuted : Theme.accentSecondary, 0.18)
                                    Text {
                                        id: srcT; anchors.centerIn: parent
                                        text: bCard.rolled ? "ROLLED BACK" : String(bCard.modelData.source || "agent").toUpperCase()
                                        color: bCard.rolled ? Theme.fgMuted : Theme.accentSecondary
                                        font.family: Theme.monoFamily; font.pixelSize: 9; font.bold: true
                                    }
                                }
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: String(bCard.modelData.createdAt || "") + "  ·  " + ((bCard.modelData.changes || []).length) + " setting(s)"
                                color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                            }
                        }

                        Rectangle {
                            visible: !bCard.rolled
                            implicitWidth: rbT.implicitWidth + 20; implicitHeight: 32; radius: 8
                            color: Theme.warning
                            Text { id: rbT; anchors.centerIn: parent; text: "↩ Rollback Bundle"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor
                                onClicked: root.rollbackBundleRequested(String(bCard.modelData.id || ""))
                            }
                        }
                    }

                    Repeater {
                        model: Array.isArray(bCard.modelData.changes) ? bCard.modelData.changes : []
                        Text {
                            required property var modelData
                            width: bCol.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: "• " + String(modelData.configName || modelData.configId) + " · " + String(modelData.key) + ": " +
                                  String(modelData.previousValue) + " → " + String(modelData.proposedValue)
                            color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
