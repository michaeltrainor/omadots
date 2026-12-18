import QtQuick

Item {
    id: root

    property var options: []
    property string mode: "segmented" // "position" | "swatch" | "segmented"
    property string value: ""
    property bool writeCurrent: false
    property color accent: Theme.accent
    property bool busy: false

    signal picked(string value)

    implicitWidth: mode === "position" ? pad.implicitWidth : chips.implicitWidth
    implicitHeight: mode === "position" ? pad.implicitHeight : chips.implicitHeight
    height: implicitHeight

    function optVal(o) { return (o && typeof o === "object") ? String(o.value) : String(o) }
    function optLabel(o) { return (o && typeof o === "object" && o.label !== undefined) ? String(o.label) : String(o) }
    function optSwatch(o) { return (o && typeof o === "object" && o.swatch) ? String(o.swatch) : "" }
    function labelFor(tok) {
        var list = root.options || []
        for (var i = 0; i < list.length; i++) {
            if (optVal(list[i]) === tok) return optLabel(list[i])
        }
        return tok
    }

    function choose(tok) {
        if (root.busy) return
        if (tok === root.value && !root.writeCurrent) return
        root.picked(tok)
    }

    Grid {
        id: pad
        visible: root.mode === "position"
        columns: 3
        rowSpacing: 4
        columnSpacing: 4

        Item { width: 58; height: 24 }
        Rectangle {
            width: 58; height: 24; radius: Theme.radiusSm
            property bool active: root.value === "top"
            color: active ? Theme.accent : Theme.darkBg
            border.width: 1; border.color: active ? Theme.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("top"); color: parent.active ? Theme.onAccent : Theme.fgSecondary
                font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("top") }
        }
        Item { width: 58; height: 24 }

        Rectangle {
            width: 58; height: 24; radius: Theme.radiusSm
            property bool active: root.value === "left"
            color: active ? Theme.accent : Theme.darkBg
            border.width: 1; border.color: active ? Theme.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("left"); color: parent.active ? Theme.onAccent : Theme.fgSecondary
                font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("left") }
        }

        Rectangle {
            width: 58; height: 24; radius: Theme.radiusSm
            color: Theme.darkerBg; border.width: 1; border.color: Theme.border
            Rectangle { visible: root.value === "top"; anchors.top: parent.top; anchors.topMargin: 3; anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 2.5; color: Theme.accent }
            Rectangle { visible: root.value === "bottom"; anchors.bottom: parent.bottom; anchors.bottomMargin: 3; anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 2.5; color: Theme.accent }
            Rectangle { visible: root.value === "left"; anchors.left: parent.left; anchors.leftMargin: 3; anchors.verticalCenter: parent.verticalCenter; width: 2.5; height: 12; color: Theme.accent }
            Rectangle { visible: root.value === "right"; anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; width: 2.5; height: 12; color: Theme.accent }
        }

        Rectangle {
            width: 58; height: 24; radius: Theme.radiusSm
            property bool active: root.value === "right"
            color: active ? Theme.accent : Theme.darkBg
            border.width: 1; border.color: active ? Theme.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("right"); color: parent.active ? Theme.onAccent : Theme.fgSecondary
                font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("right") }
        }

        Item { width: 58; height: 24 }
        Rectangle {
            width: 58; height: 24; radius: Theme.radiusSm
            property bool active: root.value === "bottom"
            color: active ? Theme.accent : Theme.darkBg
            border.width: 1; border.color: active ? Theme.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("bottom"); color: parent.active ? Theme.onAccent : Theme.fgSecondary
                font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("bottom") }
        }
        Item { width: 58; height: 24 }
    }

    // Crisp joined segmented strip
    Rectangle {
        id: chips
        visible: root.mode !== "position"
        implicitWidth: chipRow.implicitWidth + 4
        implicitHeight: 28
        radius: Theme.radius
        color: Theme.darkerBg
        border.width: 1
        border.color: Theme.border

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: root.options || []

                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property string tok: root.optVal(modelData)
                    readonly property bool selected: tok === root.value
                    readonly property string sw: root.optSwatch(modelData)

                    implicitWidth: chipInner.implicitWidth + 16
                    implicitHeight: 22
                    radius: Theme.radiusSm
                    color: selected ? Theme.accent : (chipMa.containsMouse ? Theme.lighterBg : "transparent")

                    Row {
                        id: chipInner
                        anchors.centerIn: parent
                        spacing: 5

                        Rectangle {
                            visible: root.mode === "swatch" && chip.sw !== ""
                            width: 8; height: 8; radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: chip.sw === "opaque" ? Theme.fg
                                : (chip.sw === "glassy" ? Theme.withAlpha(Theme.accent, 0.6)
                                : (chip.sw === "auto" ? Theme.withAlpha(Theme.fgMuted, 0.5) : "transparent"))
                            border.width: 1; border.color: chip.selected ? Theme.onAccent : Theme.borderStrong
                        }

                        Text {
                            textFormat: Text.PlainText
                            text: root.optLabel(chip.modelData)
                            color: chip.selected ? Theme.onAccent : Theme.fgSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.bold: chip.selected
                        }
                    }

                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.choose(chip.tok)
                    }
                }
            }
        }
    }
}
