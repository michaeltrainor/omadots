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
        width: Math.min(root.availableWidth - 56, 860)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 20
        bottomPadding: 40

        RowLayout {
            width: parent.width
            Column {
                Layout.fillWidth: true; spacing: 3
                Text { text: "Rollback Bundles"; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 18; font.bold: true }
                Text {
                    text: "Every applied Agent optimization plan or quick fix is snapshotted atomically so you can revert all touched files in one click."
                    color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width
                }
            }
            Rectangle {
                implicitWidth: rfT.implicitWidth + 16; implicitHeight: 30; radius: Theme.radiusSm
                color: Theme.darkBg; border.width: 1; border.color: Theme.border
                Text { id: rfT; anchors.centerIn: parent; text: "Refresh"; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshRequested() }
            }
        }

        Rectangle {
            visible: root.bundles.length === 0
            width: parent.width; height: 96; radius: Theme.radius
            color: Theme.darkBg; border.width: 1; border.color: Theme.border
            Text {
                anchors.centerIn: parent
                text: "No multi-file rollback bundles yet."
                color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 12
            }
        }

        Repeater {
            model: root.bundles
            Rectangle {
                id: bCard
                required property var modelData
                readonly property bool rolled: Boolean(modelData.rolledBack)
                width: parent.width; implicitHeight: bCol.implicitHeight + 20
                radius: Theme.radius; color: Theme.darkBg
                border.width: 1; border.color: rolled ? Theme.border : Theme.borderStrong

                Column {
                    id: bCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 6

                    RowLayout {
                        width: parent.width; spacing: 10
                        Column {
                            Layout.fillWidth: true; spacing: 2
                            Row {
                                spacing: 8
                                Text { textFormat: Text.PlainText; text: String(bCard.modelData.title || "Bundle"); color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: bCard.rolled ? "[ROLLED BACK]" : ("[" + String(bCard.modelData.source || "agent").toUpperCase() + "]")
                                    color: bCard.rolled ? Theme.fgMuted : Theme.accent
                                    font.family: Theme.monoFamily; font.pixelSize: 10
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
                            implicitWidth: rbT.implicitWidth + 16; implicitHeight: 28; radius: Theme.radiusSm
                            color: Theme.warning
                            Text { id: rbT; anchors.centerIn: parent; text: "Rollback"; color: Theme.darkerBg; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor
                                onClicked: root.rollbackBundleRequested(String(bCard.modelData.id || ""))
                            }
                        }
                    }

                    Repeater {
                        model: ((bCard.modelData.changes) && typeof (bCard.modelData.changes).length === "number" && typeof (bCard.modelData.changes) !== "string") ? bCard.modelData.changes : []
                        Text {
                            required property var modelData
                            width: bCol.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: "  " + String(modelData.configName || modelData.configId) + " · " + String(modelData.key) + ": " +
                                  String(modelData.previousValue) + " -> " + String(modelData.proposedValue)
                            color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
