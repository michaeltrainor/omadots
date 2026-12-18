import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ScrollView {
    id: root

    property var profileData: null
    property var updatesData: null
    property var pinnedItems: []
    property var configs: []
    property bool busy: false

    signal openConfig(string configId, string focusKey)
    signal openPage(string pageName)
    signal openAgentAudit()
    signal applyLocalRec(var rec)
    signal setSetting(string configId, string key, string value, string valueType)
    signal runQuickUpdate()

    clip: true
    contentWidth: availableWidth

    Column {
        width: Math.min(root.availableWidth - 56, 980)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 22
        bottomPadding: 40

        // Clean Header Strip
        RowLayout {
            width: parent.width
            spacing: 16

            Column {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    text: "System Overview"
                    color: Theme.fgBright
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    font.bold: true
                }
                Text {
                    width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                    text: {
                        var hw = root.profileData && root.profileData.hardware
                        if (!hw) return "Reading hardware & Omarchy configuration…"
                        var gpu = (((hw.gpus) && typeof (hw.gpus).length === "number" && typeof (hw.gpus) !== "string") && hw.gpus.length > 0) ? ("  ·  " + hw.gpus[0]) : ""
                        return String(hw.cpuModel || "CPU") + " (" + String(hw.cpuCores || 1) + "t)  ·  " +
                               String(hw.ramTotalGb || 0) + " GB RAM" + gpu
                    }
                    color: Theme.fgMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: 11
                }
            }

            Rectangle {
                implicitWidth: audBtnRow.implicitWidth + 20; implicitHeight: 30; radius: Theme.radiusSm
                color: Theme.accent
                Row {
                    id: audBtnRow; anchors.centerIn: parent; spacing: 6
                    Text { text: "\u{F0674}"; color: Theme.onAccent; font.family: Theme.monoFamily; font.pixelSize: 13 }
                    Text { text: "Performance Audit"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openAgentAudit() }
            }
        }

        // Unified 3-column Status Strip (1 crisp hairline container, not puffy cards)
        Rectangle {
            width: parent.width
            implicitHeight: statusGrid.implicitHeight
            radius: Theme.radius
            color: Theme.darkBg
            border.width: 1; border.color: Theme.border

            GridLayout {
                id: statusGrid
                width: parent.width
                columns: width > 680 ? 3 : 1
                columnSpacing: 0
                rowSpacing: 0

                // Cell 1: Efficiency Score
                Item {
                    id: effCell
                    Layout.fillWidth: true
                    implicitHeight: 92
                    readonly property int score: Number(root.profileData && root.profileData.efficiency && root.profileData.efficiency.score || 92)
                    readonly property string grade: String(root.profileData && root.profileData.efficiency && root.profileData.efficiency.grade || "A")
                    readonly property color scoreColor: score >= 88 ? Theme.success : (score >= 72 ? Theme.warning : Theme.danger)

                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 14
                        Column {
                            spacing: 1
                            Text {
                                text: String(effCell.score)
                                color: effCell.scoreColor
                                font.family: Theme.monoFamily; font.pixelSize: 26; font.bold: true
                            }
                            Text {
                                text: "GRADE " + effCell.grade
                                color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10
                            }
                        }
                        Column {
                            Layout.fillWidth: true; spacing: 3
                            Text { text: "Efficiency"; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                                text: String(root.profileData && root.profileData.efficiency && root.profileData.efficiency.summary || "Analyzing setup…")
                                color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                            }
                        }
                    }

                    Rectangle {
                        visible: statusGrid.columns === 3
                        anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                        anchors.topMargin: 12; anchors.bottomMargin: 12
                        width: 1; color: Theme.border
                    }
                }

                // Cell 2: Updates
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 92

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Updates"; color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text {
                                textFormat: Text.PlainText
                                text: String(root.updatesData && root.updatesData.channel || "stable")
                                color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10
                            }
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: String(root.updatesData && root.updatesData.updateSummary || "Checking…")
                            color: (root.updatesData && root.updatesData.updatesAvailable) ? Theme.accent : Theme.fgMuted
                            font.family: Theme.fontFamily; font.pixelSize: 11
                        }
                        Row {
                            spacing: 12
                            Text {
                                text: "Run update ->"
                                color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runQuickUpdate() }
                            }
                            Text {
                                text: "Maintenance"
                                color: Theme.fgSecondary; font.family: Theme.monoFamily; font.pixelSize: 11
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openPage("updates") }
                            }
                        }
                    }

                    Rectangle {
                        visible: statusGrid.columns === 3
                        anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                        anchors.topMargin: 12; anchors.bottomMargin: 12
                        width: 1; color: Theme.border
                    }
                }

                // Cell 3: Coverage
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 92

                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 18
                        Column {
                            spacing: 2
                            Text { text: String(root.configs.length); color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 20; font.bold: true }
                            Text { text: "Modules"; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11 }
                        }
                        Column {
                            spacing: 2
                            Text {
                                text: String(root.profileData && root.profileData.stats && root.profileData.stats.dirtyGitCount || 0)
                                color: Number(root.profileData && root.profileData.stats && root.profileData.stats.dirtyGitCount || 0) > 0 ? Theme.warning : Theme.fgBright
                                font.family: Theme.monoFamily; font.pixelSize: 20; font.bold: true
                            }
                            Text { text: "Dirty Git"; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11 }
                        }
                        Column {
                            spacing: 2
                            Text {
                                text: String(root.profileData && root.profileData.stats && root.profileData.stats.bundleCount || 0)
                                color: Theme.fgBright; font.family: Theme.monoFamily; font.pixelSize: 20; font.bold: true
                            }
                            Text { text: "Bundles"; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11 }
                        }
                    }
                }
            }
        }

        // Local Instant Efficiency Findings
        Column {
            visible: root.profileData && root.profileData.efficiency && ((root.profileData.efficiency.recommendations) && typeof (root.profileData.efficiency.recommendations).length === "number" && typeof (root.profileData.efficiency.recommendations) !== "string") && root.profileData.efficiency.recommendations.length > 0
            width: parent.width
            spacing: 8

            Text { text: "SUGGESTED OPTIMIZATIONS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }

            Rectangle {
                width: parent.width
                implicitHeight: recListCol.implicitHeight
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.border

                Column {
                    id: recListCol
                    width: parent.width
                    Repeater {
                        model: (root.profileData && root.profileData.efficiency && root.profileData.efficiency.recommendations) || []
                        Item {
                            id: recRowWrap
                            required property var modelData
                            required property int index
                            width: recListCol.width
                            implicitHeight: recRow.implicitHeight + 20

                            RowLayout {
                                id: recRow
                                anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 14; anchors.rightMargin: 14
                                spacing: 12

                                Column {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        textFormat: Text.PlainText
                                        text: "[" + String(recRowWrap.modelData.category || "Efficiency") + "]  " + String(recRowWrap.modelData.title || "")
                                        color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true
                                    }
                                    Text {
                                        width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                                        text: String(recRowWrap.modelData.reason || "")
                                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                                    }
                                }

                                Rectangle {
                                    implicitWidth: fixLbl.implicitWidth + 16; implicitHeight: 26; radius: Theme.radiusSm
                                    color: Theme.accent
                                    Text { id: fixLbl; anchors.centerIn: parent; text: "Apply"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyLocalRec(recRowWrap.modelData) }
                                }
                            }

                            Rectangle {
                                visible: recRowWrap.index < ((root.profileData.efficiency.recommendations || []).length - 1)
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.leftMargin: 14; anchors.rightMargin: 14
                                height: 1; color: Theme.border
                            }
                        }
                    }
                }
            }
        }

        // Pinned Quick Controls (synced with Bar Quick Menu)
        Column {
            visible: root.pinnedItems.length > 0
            width: parent.width
            spacing: 8

            RowLayout {
                width: parent.width
                Text { text: "PINNED QUICK CONTROLS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }
                Item { Layout.fillWidth: true }
                Text { text: "Synced with Bar Quick Menu"; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11 }
            }

            Rectangle {
                width: parent.width
                implicitHeight: pinGrid.implicitHeight + 16
                radius: Theme.radius; color: Theme.darkBg; border.width: 1; border.color: Theme.border

                GridLayout {
                    id: pinGrid
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                    columns: width > 640 ? 2 : 1
                    columnSpacing: 8
                    rowSpacing: 6

                    Repeater {
                        model: root.pinnedItems
                        Rectangle {
                            id: pinCard
                            required property var modelData
                            readonly property var item: modelData.item
                            Layout.fillWidth: true
                            height: 44
                            radius: Theme.radiusSm
                            color: pinMa.containsMouse ? Theme.lighterBg : Theme.bg
                            border.width: 1; border.color: Theme.border

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                AppBrandIcon {
                                    tileSize: 22
                                    iconSource: pinCard.modelData.isSystemModule ? "" : String(pinCard.modelData.iconSource || "")
                                    iconGlyph: String(pinCard.modelData.icon || "\u{F062E}")
                                }
                                Column {
                                    Layout.fillWidth: true; spacing: 0
                                    Text {
                                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                        text: String(pinCard.item.label || pinCard.modelData.key)
                                        color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                        text: String(pinCard.modelData.configName || "")
                                        color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 10
                                    }
                                }

                                // Bool inline switch
                                Rectangle {
                                    visible: pinCard.item.type === "bool"
                                    readonly property bool checked: Boolean(pinCard.item.value)
                                    width: 34; height: 18; radius: Theme.radiusSm
                                    color: checked ? Theme.accent : Theme.darkerBg
                                    border.width: 1; border.color: checked ? Theme.accent : Theme.borderStrong
                                    Rectangle {
                                        width: 12; height: 12; radius: 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: parent.checked ? (parent.width - width - 3) : 3
                                        color: parent.checked ? Theme.onAccent : Theme.fgMuted
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setSetting(pinCard.modelData.configId, pinCard.modelData.key, (!Boolean(pinCard.item.value)) ? "true" : "false", "bool")
                                    }
                                }

                                Text {
                                    visible: pinCard.item.type !== "bool"
                                    textFormat: Text.PlainText
                                    text: String(pinCard.item.value)
                                    color: Theme.accent; font.family: Theme.monoFamily; font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: pinMa; anchors.fill: parent; hoverEnabled: true; z: -1; cursorShape: Qt.PointingHandCursor
                                onClicked: root.openConfig(pinCard.modelData.configId, pinCard.modelData.key)
                            }
                        }
                    }
                }
            }
        }

        // All Modules Compact Directory Grid
        Column {
            width: parent.width
            spacing: 8

            Text { text: "ALL MODULES & INSTALLED APPS"; color: Theme.fgMuted; font.family: Theme.monoFamily; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8 }

            GridLayout {
                width: parent.width
                columns: width > 780 ? 3 : (width > 480 ? 2 : 1)
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.configs
                    Rectangle {
                        id: modTile
                        required property var modelData
                        Layout.fillWidth: true
                        height: 54
                        radius: Theme.radius
                        color: tileMa.containsMouse ? Theme.lighterBg : Theme.darkBg
                        border.width: 1
                        border.color: tileMa.containsMouse ? Theme.accent : Theme.border

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            AppBrandIcon {
                                tileSize: 26
                                active: tileMa.containsMouse
                                iconSource: modTile.modelData.isSystemModule ? "" : String(modTile.modelData.iconSource || "")
                                iconGlyph: String(modTile.modelData.icon || "\u{F062E}")
                                dimmed: !modTile.modelData.exists
                            }
                            Column {
                                Layout.fillWidth: true; spacing: 1
                                Text {
                                    width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                    text: String(modTile.modelData.name || modTile.modelData.id)
                                    color: Theme.fgBright; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                    text: String(modTile.modelData.tagline || modTile.modelData.displayPath || "")
                                    color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                                }
                            }
                        }
                        MouseArea {
                            id: tileMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.openConfig(String(modTile.modelData.id), "")
                        }
                    }
                }
            }
        }
    }
}
