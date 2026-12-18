import QtQuick

// Scroll-safe, crisp Omarchy slider (strictly Theme-coupled, no wheel hijacking).
Item {
    id: root

    property real value: 0
    property real minimum: 0
    property real maximum: 100
    property real step: 1
    property bool integer: false
    property color fillColor: Theme.accent
    property bool dragging: false
    property real liveValue: value

    onValueChanged: if (!dragging) liveValue = value

    signal moved(real value)
    signal released(real value)

    implicitWidth: 180
    implicitHeight: 24

    readonly property real range: Math.max(0.0001, maximum - minimum)
    readonly property real progress: Math.max(0, Math.min(1, (liveValue - minimum) / range))

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        height: 4
        radius: 2
        color: Theme.selection
    }

    Rectangle {
        anchors.verticalCenter: track.verticalCenter
        anchors.left: track.left
        height: track.height
        radius: track.radius
        color: root.fillColor
        width: track.width * root.progress

        Behavior on width {
            enabled: !root.dragging
            NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        id: knob
        width: 13
        height: 13
        radius: Theme.radiusSm
        color: root.fillColor
        border.width: 1.5
        border.color: Theme.bg
        anchors.verticalCenter: track.verticalCenter
        x: track.x + track.width * root.progress - width / 2
        scale: (mouseArea.containsMouse || root.dragging) ? 1.15 : 1.0

        Behavior on x {
            enabled: !root.dragging
            NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        scrollGestureEnabled: false
        cursorShape: Qt.PointingHandCursor

        function valueFromX(px) {
            if (track.width <= 0) return root.minimum
            var frac = Math.max(0, Math.min(1, (px - track.x) / track.width))
            var raw = root.minimum + frac * root.range
            if (root.step > 0) {
                raw = root.minimum + Math.round((raw - root.minimum) / root.step) * root.step
            }
            if (root.integer) raw = Math.round(raw)
            else raw = Math.round(raw * 1000) / 1000
            return Math.max(root.minimum, Math.min(root.maximum, raw))
        }

        onPressed: function(mouse) {
            root.dragging = true
            root.liveValue = valueFromX(mouse.x)
            root.moved(root.liveValue)
        }
        onPositionChanged: function(mouse) {
            if (!root.dragging) return
            root.liveValue = valueFromX(mouse.x)
            root.moved(root.liveValue)
        }
        onReleased: {
            if (!root.dragging) return
            root.dragging = false
            root.released(root.liveValue)
        }
        onCanceled: {
            root.dragging = false
            root.liveValue = root.value
        }
    }
}
