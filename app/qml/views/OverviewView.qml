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
        width: root.availableWidth - 48
        x: 24
        y: 22
        spacing: 18
        bottomPadding: 36

        // Top hero header
        RowLayout {
            width: parent.width
            spacing: 16

            Column {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    text: "Omarchy Command & Settings Hub"
                    color: Theme.fg
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    textFormat: Text.PlainText
                    text: {
                        var hw = root.profileData && root.profileData.hardware
                        if (!hw) return "Loading live hardware & Omarchy configuration profile…"
                        var gpu = (Array.isArray(hw.gpus) && hw.gpus.length > 0) ? (" · " + hw.gpus[0]) : ""
                        return String(hw.cpuModel || "CPU") + " (" + String(hw.cpuCores || 1) + " threads) · " +
                               String(hw.ramTotalGb || 0) + " GB RAM" + gpu
                    }
                    color: Theme.fgMuted
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    width: parent.width
                }
            }

            Rectangle {
                implicitWidth: grkBtnRow.implicitWidth + 24
                implicitHeight: 38
                radius: 10
                color: Theme.withAlpha(Theme.accentSecondary, 0.16)
                border.width: 1
                border.color: Theme.withAlpha(Theme.accentSecondary, 0.50)

                Row {
                    id: grkBtnRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "\u{F0674}"; color: Theme.accentSecondary; font.family: Theme.monoFamily; font.pixelSize: 15 }
                    Text { text: "Audit with Agent"; color: Theme.accentSecondary; font.pixelSize: 13; font.bold: true }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openAgentAudit() }
            }
        }

        // Top 3 Metric Cards (Efficiency Score, System Updates, Managed Modules)
        GridLayout {
            width: parent.width
            columns: width > 780 ? 3 : 1
            columnSpacing: 14
            rowSpacing: 14

            // Card 1: Efficiency Score
            Rectangle {
                id: effCard
                Layout.fillWidth: true
                implicitHeight: 122
                radius: 13
                color: Theme.surface
                border.width: 1; border.color: Theme.border

                readonly property int score: Number(root.profileData && root.profileData.efficiency && root.profileData.efficiency.score || 92)
                readonly property string grade: String(root.profileData && root.profileData.efficiency && root.profileData.efficiency.grade || "A")
                readonly property color scoreColor: score >= 88 ? Theme.success : (score >= 72 ? Theme.warning : Theme.danger)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    Rectangle {
                        width: 62; height: 62; radius: 31
                        color: Theme.withAlpha(effCard.scoreColor, 0.14)
                        border.width: 2.5
                        border.color: effCard.scoreColor
                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(effCard.score)
                                color: effCard.scoreColor
                                font.pixelSize: 20
                                font.bold: true
                                font.family: Theme.monoFamily
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Grade " + effCard.grade
                                color: Theme.fgMuted
                                font.pixelSize: 9
                            }
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Efficiency Score"; color: Theme.fg; font.pixelSize: 14; font.bold: true }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                            text: String(root.profileData && root.profileData.efficiency && root.profileData.efficiency.summary || "Analyzing desktop configuration…")
                            color: Theme.fgMuted
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // Card 2: Updates & Version
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 122
                radius: 13
                color: Theme.surface
                border.width: 1
                border.color: (root.updatesData && root.updatesData.updatesAvailable) ? Theme.accentSecondary : Theme.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Omarchy Updates"
                            color: Theme.fg; font.pixelSize: 14; font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: chLbl.implicitWidth + 12; implicitHeight: 20; radius: 10
                            color: Theme.withAlpha(Theme.accent, 0.16)
                            Text {
                                id: chLbl; anchors.centerIn: parent; textFormat: Text.PlainText
                                text: String(root.updatesData && root.updatesData.channel || "stable")
                                color: Theme.accent; font.pixelSize: 10; font.family: Theme.monoFamily
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        text: String(root.updatesData && root.updatesData.updateSummary || "Checking update status…")
                        color: (root.updatesData && root.updatesData.updatesAvailable) ? Theme.accentSecondary : Theme.fgMuted
                        font.pixelSize: 12
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            implicitWidth: updTxt.implicitWidth + 18; implicitHeight: 28; radius: 7
                            color: Theme.accentSecondary
                            Text { id: updTxt; anchors.centerIn: parent; text: "Run Update"; color: Theme.bg; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runQuickUpdate() }
                        }
                        Rectangle {
                            implicitWidth: mntTxt.implicitWidth + 14; implicitHeight: 28; radius: 7
                            color: Theme.surfaceElevated; border.width: 1; border.color: Theme.border
                            Text { id: mntTxt; anchors.centerIn: parent; text: "Maintenance →"; color: Theme.fg; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openPage("updates") }
                        }
                    }
                }
            }

            // Card 3: Coverage & Rollback Safety
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 122
                radius: 13
                color: Theme.surface
                border.width: 1; border.color: Theme.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 6

                    Text { text: "Managed Surface"; color: Theme.fg; font.pixelSize: 14; font.bold: true }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        Column {
                            Text {
                                text: String(root.configs.length)
                                color: Theme.accent; font.pixelSize: 22; font.bold: true; font.family: Theme.monoFamily
                            }
                            Text { text: "Modules & Apps"; color: Theme.fgMuted; font.pixelSize: 11 }
                        }
                        Column {
                            Text {
                                text: String(root.profileData && root.profileData.stats && root.profileData.stats.dirtyGitCount || 0)
                                color: Theme.warning; font.pixelSize: 22; font.bold: true; font.family: Theme.monoFamily
                            }
                            Text { text: "Dirty Git Files"; color: Theme.fgMuted; font.pixelSize: 11 }
                        }
                        Column {
                            Text {
                                text: String(root.profileData && root.profileData.stats && root.profileData.stats.bundleCount || 0)
                                color: Theme.success; font.pixelSize: 22; font.bold: true; font.family: Theme.monoFamily
                            }
                            Text { text: "Undo Bundles"; color: Theme.fgMuted; font.pixelSize: 11 }
                        }
                    }
                }
            }
        }

        // Local Offline Efficiency Quick Wins (when detected)
        Column {
            visible: root.profileData && root.profileData.efficiency && Array.isArray(root.profileData.efficiency.recommendations) && root.profileData.efficiency.recommendations.length > 0
            width: parent.width
            spacing: 10

            Text {
                text: "Instant Efficiency Suggestions"
                color: Theme.fg
                font.pixelSize: 15
                font.bold: true
            }

            Repeater {
                model: (root.profileData && root.profileData.efficiency && root.profileData.efficiency.recommendations) || []

                Rectangle {
                    id: recCard
                    required property var modelData
                    width: parent.width
                    implicitHeight: recRow.implicitHeight + 24
                    radius: 11
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.warning, 0.35)

                    RowLayout {
                        id: recRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 12

                        Column {
                            Layout.fillWidth: true
                            spacing: 4
                            Row {
                                spacing: 8
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: catT.implicitWidth + 10; implicitHeight: 18; radius: 9
                                    color: Theme.withAlpha(Theme.warning, 0.18)
                                    Text { id: catT; anchors.centerIn: parent; text: String(recCard.modelData.category || "Efficiency"); color: Theme.warning; font.pixelSize: 10; font.bold: true }
                                }
                                Text {
                                    textFormat: Text.PlainText
                                    text: String(recCard.modelData.title || "")
                                    color: Theme.fg; font.pixelSize: 13; font.bold: true
                                }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                textFormat: Text.PlainText
                                text: String(recCard.modelData.reason || "")
                                color: Theme.fgMuted; font.pixelSize: 12
                            }
                        }

                        Rectangle {
                            implicitWidth: fixLbl.implicitWidth + 20; implicitHeight: 32; radius: 8
                            color: Theme.success
                            Text { id: fixLbl; anchors.centerIn: parent; text: "Apply Fix"; color: Theme.bg; font.pixelSize: 12; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyLocalRec(recCard.modelData) }
                        }
                    }
                }
            }
        }

        // Pinned Quick Controls (synced live with the Bar Quick Menu!)
        Column {
            visible: root.pinnedItems.length > 0
            width: parent.width
            spacing: 10

            RowLayout {
                width: parent.width
                Text { text: "Pinned Quick Controls"; color: Theme.fg; font.pixelSize: 15; font.bold: true }
                Text { text: "Synced with the Omarchy Bar Shortcut Menu"; color: Theme.fgMuted; font.pixelSize: 12 }
                Item { Layout.fillWidth: true }
            }

            GridLayout {
                width: parent.width
                columns: width > 780 ? 2 : 1
                columnSpacing: 12
                rowSpacing: 10

                Repeater {
                    model: root.pinnedItems

                    Rectangle {
                        id: pinCard
                        required property var modelData
                        readonly property var item: modelData.item
                        readonly property color accentBrand: Theme.parseColorOr(String(modelData.brandColor || ""), Theme.accent)
                        Layout.fillWidth: true
                        implicitHeight: pinCol.implicitHeight + 22
                        radius: 11
                        color: Theme.surface
                        border.width: 1; border.color: Theme.border

                        Column {
                            id: pinCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                width: parent.width
                                spacing: 8
                                AppBrandIcon {
                                    tileSize: 26
                                    iconSource: String(pinCard.modelData.iconSource || "")
                                    iconGlyph: String(pinCard.modelData.icon || "\u{F062E}")
                                    brandColor: pinCard.accentBrand
                                }
                                Column {
                                    Layout.fillWidth: true
                                    Text {
                                        textFormat: Text.PlainText
                                        text: String(pinCard.item.label || pinCard.modelData.key)
                                        color: Theme.fg; font.pixelSize: 13; font.bold: true
                                        elide: Text.ElideRight; width: parent.width
                                    }
                                    Text {
                                        textFormat: Text.PlainText
                                        text: String(pinCard.modelData.configName || "")
                                        color: Theme.fgMuted; font.pixelSize: 11
                                    }
                                }

                                // Quick toggle inline when bool
                                Rectangle {
                                    visible: pinCard.item.type === "bool"
                                    readonly property bool checked: Boolean(pinCard.item.value)
                                    width: 40; height: 22; radius: 11
                                    color: checked ? pinCard.accentBrand : Theme.borderStrong
                                    Rectangle {
                                        width: 16; height: 16; radius: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: parent.checked ? (parent.width - width - 3) : 3
                                        color: Theme.bg
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setSetting(pinCard.modelData.configId, pinCard.modelData.key, (!Boolean(pinCard.item.value)) ? "true" : "false", "bool")
                                    }
                                }

                                Rectangle {
                                    visible: pinCard.item.type !== "bool"
                                    implicitWidth: valBadge.implicitWidth + 14; implicitHeight: 24; radius: 7
                                    color: Theme.withAlpha(pinCard.accentBrand, 0.16)
                                    Text {
                                        id: valBadge; anchors.centerIn: parent; textFormat: Text.PlainText
                                        text: String(pinCard.item.value)
                                        color: pinCard.accentBrand; font.family: Theme.monoFamily; font.pixelSize: 11; font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openConfig(pinCard.modelData.configId, pinCard.modelData.key)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // All Modules Quick Launch Grid
        Column {
            width: parent.width
            spacing: 10

            Text { text: "Jump Into Any Module or App"; color: Theme.fg; font.pixelSize: 15; font.bold: true }

            GridLayout {
                width: parent.width
                columns: width > 900 ? 3 : (width > 560 ? 2 : 1)
                columnSpacing: 12
                rowSpacing: 10

                Repeater {
                    model: root.configs

                    Rectangle {
                        id: modTile
                        required property var modelData
                        readonly property color accentBrand: Theme.parseColorOr(String(modelData.brandColor || ""), Theme.accent)
                        Layout.fillWidth: true
                        height: 68
                        radius: 11
                        color: tileMa.containsMouse ? Theme.surfaceElevated : Theme.surface
                        border.width: 1
                        border.color: tileMa.containsMouse ? Theme.withAlpha(accentBrand, 0.6) : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            AppBrandIcon {
                                tileSize: 36
                                iconSource: String(modTile.modelData.iconSource || "")
                                iconGlyph: String(modTile.modelData.icon || "\u{F062E}")
                                brandColor: modTile.accentBrand
                                dimmed: !modTile.modelData.exists
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: String(modTile.modelData.name || modTile.modelData.id)
                                    color: Theme.fg; font.pixelSize: 13; font.bold: true
                                }
                                Text {
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: String(modTile.modelData.tagline || modTile.modelData.displayPath || "")
                                    color: Theme.fgMuted; font.pixelSize: 11
                                }
                            }
                        }

                        MouseArea {
                            id: tileMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openConfig(String(modTile.modelData.id), "")
                        }
                    }
                }
            }
        }
    }
}
