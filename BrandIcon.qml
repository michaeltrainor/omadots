import QtQuick
import qs.Commons
import qs.Commons as Commons

// Branded app icon tile: subtle brand-tinted surface + border carrying either
// the app's real SVG/PNG icon or a brand-colored Nerd Font glyph fallback.
Rectangle {
  id: root

  property string iconSource: ""
  property string iconGlyph: "\u{F107B}"
  property color brandColor: Commons.Color.accent
  property real tileSize: Style.space(30)
  property bool dimmed: false

  readonly property real glyphBox: Math.round(tileSize * 0.68)
  readonly property bool hasValidImage: iconSource !== "" && img.status === Image.Ready

  implicitWidth: tileSize
  implicitHeight: tileSize
  width: tileSize
  height: tileSize
  radius: Math.max(Style.cornerRadius, Math.round(tileSize * 0.22))
  color: Qt.rgba(brandColor.r, brandColor.g, brandColor.b, dimmed ? 0.08 : 0.16)
  border.width: 1
  border.color: Qt.rgba(brandColor.r, brandColor.g, brandColor.b, dimmed ? 0.22 : 0.42)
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
    font.family: Style.font.family
    font.pixelSize: Math.round(root.tileSize * 0.56)
  }
}
