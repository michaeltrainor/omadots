import QtQuick

// Minimal Omarchy-native monochrome/accent icon tile — strictly follows active Omarchy theme.
Rectangle {
    id: root

    property string iconSource: ""
    property string iconGlyph: "\u{F062E}"
    property color brandColor: Theme.accent
    property bool active: false
    property real tileSize: 24
    property bool dimmed: false

    readonly property real glyphBox: Math.round(tileSize * 0.68)
    readonly property bool hasValidImage: iconSource !== "" && img.status === Image.Ready

    implicitWidth: tileSize
    implicitHeight: tileSize
    width: tileSize
    height: tileSize
    radius: Theme.radiusSm
    color: active ? Theme.withAlpha(Theme.accent, 0.16) : Theme.lighterBg
    border.width: 1
    border.color: active ? Theme.withAlpha(Theme.accent, 0.50) : Theme.border
    opacity: dimmed ? 0.55 : 1.0

    Image {
        id: img
        visible: root.hasValidImage
        anchors.centerIn: parent
        width: root.glyphBox
        height: root.glyphBox
        sourceSize: Qt.size(Math.round(root.glyphBox * 2), Math.round(root.glyphBox * 2))
        source: root.iconSource
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }

    Text {
        visible: !root.hasValidImage
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: root.iconGlyph
        color: root.active ? Theme.accent : Theme.fgSecondary
        font.family: Theme.monoFamily
        font.pixelSize: Math.round(root.tileSize * 0.56)
    }
}
