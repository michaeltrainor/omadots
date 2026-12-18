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

    implicitWidth: parent ? parent.width : 360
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
        rowSpacing: 6
        columnSpacing: 6

        Item { width: 64; height: 28 }
        Rectangle {
            width: 64; height: 28; radius: 7
            property bool active: root.value === "top"
            color: active ? Theme.withAlpha(root.accent, 0.22) : Theme.surfaceElevated
            border.width: 1
            border.color: active ? root.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("top"); color: parent.active ? Theme.fg : Theme.fgMuted
                font.pixelSize: 12; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("top") }
        }
        Item { width: 64; height: 28 }

        Rectangle {
            width: 64; height: 28; radius: 7
            property bool active: root.value === "left"
            color: active ? Theme.withAlpha(root.accent, 0.22) : Theme.surfaceElevated
            border.width: 1
            border.color: active ? root.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("left"); color: parent.active ? Theme.fg : Theme.fgMuted
                font.pixelSize: 12; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("left") }
        }

        // Mini screen preview
        Rectangle {
            width: 64; height: 28; radius: 6
            color: Theme.bg
            border.width: 1; border.color: Theme.borderStrong
            Rectangle { visible: root.value === "top"; anchors.top: parent.top; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 3; radius: 1.5; color: root.accent }
            Rectangle { visible: root.value === "bottom"; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 3; radius: 1.5; color: root.accent }
            Rectangle { visible: root.value === "left"; anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 14; radius: 1.5; color: root.accent }
            Rectangle { visible: root.value === "right"; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 14; radius: 1.5; color: root.accent }
        }

        Rectangle {
            width: 64; height: 28; radius: 7
            property bool active: root.value === "right"
            color: active ? Theme.withAlpha(root.accent, 0.22) : Theme.surfaceElevated
            border.width: 1
            border.color: active ? root.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("right"); color: parent.active ? Theme.fg : Theme.fgMuted
                font.pixelSize: 12; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("right") }
        }

        Item { width: 64; height: 28 }
        Rectangle {
            width: 64; height: 28; radius: 7
            property bool active: root.value === "bottom"
            color: active ? Theme.withAlpha(root.accent, 0.22) : Theme.surfaceElevated
            border.width: 1
            border.color: active ? root.accent : Theme.border
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.labelFor("bottom"); color: parent.active ? Theme.fg : Theme.fgMuted
                font.pixelSize: 12; font.bold: parent.active
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("bottom") }
        }
        Item { width: 64; height: 28 }
    }

    Flow {
        id: chips
        visible: root.mode !== "position"
        width: parent.width
        spacing: 6

        Repeater {
            model: root.options || []

            Rectangle {
                id: chip
                required property var modelData
                readonly property string tok: root.optVal(modelData)
                readonly property bool selected: tok === root.value
                readonly property string sw: root.optSwatch(modelData)

                implicitWidth: chipRow.implicitWidth + 22
                implicitHeight: 30
                radius: 8
                color: selected
                    ? Theme.withAlpha(root.accent, 0.22)
                    : (chipMa.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated)
                border.width: 1
                border.color: selected ? root.accent : Theme.border

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        visible: root.mode === "swatch" && chip.sw !== ""
                        width: 10; height: 10; radius: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: chip.sw === "opaque" ? Theme.fgMuted
                            : (chip.sw === "glassy" ? Theme.withAlpha(root.accent, 0.55)
                            : (chip.sw === "auto" ? Theme.withAlpha(root.accent, 0.28) : "transparent"))
                        border.width: 1
                        border.color: Theme.borderStrong
                    }

                    Text {
                        textFormat: Text.PlainText
                        text: root.optLabel(chip.modelData)
                        color: chip.selected ? Theme.fg : Theme.fgMuted
                        font.pixelSize: 12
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
