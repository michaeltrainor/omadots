import QtQuick

Rectangle {
    id: root

    property string iconSource: ""
    property string iconGlyph: "\u{F062E}"
    property color brandColor: Theme.accent
    property real tileSize: 34
    property bool dimmed: false

    readonly property real glyphBox: Math.round(tileSize * 0.64)
    readonly property bool hasValidImage: iconSource !== "" && img.status === Image.Ready

    implicitWidth: tileSize
    implicitHeight: tileSize
    width: tileSize
    height: tileSize
    radius: Math.max(8, Math.round(tileSize * 0.24))
    color: Theme.withAlpha(brandColor, dimmed ? 0.08 : 0.16)
    border.width: 1
    border.color: Theme.withAlpha(brandColor, dimmed ? 0.20 : 0.42)
    opacity: dimmed ? 0.65 : 1.0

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
        color: root.brandColor
        font.family: Theme.monoFamily
        font.pixelSize: Math.round(root.tileSize * 0.50)
    }
}
