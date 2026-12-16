import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Visual pickers for settings whose values are a small set of positions,
// materials, or short names. Values stay the config tokens; labels are display text.
Item {
  id: root

  required property var options
  required property string mode
  property string value: ""
  // A shown default is not in the file yet. Clicking it writes that default.
  property bool writeCurrent: false
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property bool busy: false

  signal picked(string value)

  implicitWidth: parent ? parent.width : Style.space(320)
  implicitHeight: mode === "position" ? pad.implicitHeight : chips.implicitHeight
  height: implicitHeight

  function optionValue(option) {
    return (option && typeof option === "object") ? String(option.value) : String(option)
  }

  function optionLabel(option) {
    var raw = (option && typeof option === "object" && option.label !== undefined) ? String(option.label) : String(option)
    return Model.sanitizePlain(raw, 24)
  }

  function optionTip(option) {
    var raw = (option && typeof option === "object" && option.tooltip) ? String(option.tooltip) : ""
    return Model.sanitizePlain(raw, 90)
  }

  function optionSwatch(option) {
    return (option && typeof option === "object" && option.swatch) ? String(option.swatch) : ""
  }

  function hasValue(token) {
    var list = root.options || []
    for (var i = 0; i < list.length; i++) {
      if (root.optionValue(list[i]) === token) return true
    }
    return false
  }

  function labelFor(token) {
    var list = root.options || []
    for (var i = 0; i < list.length; i++) {
      if (root.optionValue(list[i]) === token) return root.optionLabel(list[i])
    }
    return Model.sanitizePlain(token, 24)
  }

  function swatchFill(name) {
    if (name === "opaque") return Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
    if (name === "glassy") return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.34)
    if (name === "auto") return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
    return "transparent"
  }

  function choose(token) {
    if (root.busy) return
    if (root.mode === "position" && !root.hasValue(token)) return
    if (token === root.value && !root.writeCurrent) return
    root.picked(token)
  }

  Grid {
    id: pad
    visible: root.mode === "position"
    columns: 3
    rowSpacing: Style.space(4)
    columnSpacing: Style.space(4)
    anchors.horizontalCenter: parent.horizontalCenter
    height: implicitHeight

    Item { width: topEdge.implicitWidth; height: topEdge.implicitHeight }

    Button {
      id: topEdge
      text: root.labelFor("top")
      selected: root.value === "top"
      bordered: true
      enabled: !root.busy
      foreground: root.foreground
      accent: root.accent
      fontSize: Style.font.caption
      onClicked: root.choose("top")
    }

    Item { width: topEdge.implicitWidth; height: topEdge.implicitHeight }

    Button {
      id: leftEdge
      text: root.labelFor("left")
      selected: root.value === "left"
      bordered: true
      enabled: !root.busy
      foreground: root.foreground
      accent: root.accent
      fontSize: Style.font.caption
      onClicked: root.choose("left")
    }

    Rectangle {
      id: screen
      width: Math.max(topEdge.implicitWidth, Style.space(54))
      height: topEdge.implicitHeight
      radius: Style.cornerRadius
      color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06)
      border.width: 1
      border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.28)

      Rectangle {
        width: parent.width * 0.42
        height: Style.space(3)
        radius: height / 2
        color: root.accent
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Style.space(5)
        visible: root.value === "top"
      }
      Rectangle {
        width: parent.width * 0.42
        height: Style.space(3)
        radius: height / 2
        color: root.accent
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(5)
        visible: root.value === "bottom"
      }
      Rectangle {
        width: Style.space(3)
        height: parent.height * 0.42
        radius: width / 2
        color: root.accent
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: Style.space(5)
        visible: root.value === "left"
      }
      Rectangle {
        width: Style.space(3)
        height: parent.height * 0.42
        radius: width / 2
        color: root.accent
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: Style.space(5)
        visible: root.value === "right"
      }
    }

    Button {
      text: root.labelFor("right")
      selected: root.value === "right"
      bordered: true
      enabled: !root.busy
      foreground: root.foreground
      accent: root.accent
      fontSize: Style.font.caption
      onClicked: root.choose("right")
    }

    Item { width: topEdge.implicitWidth; height: topEdge.implicitHeight }

    Button {
      text: root.labelFor("bottom")
      selected: root.value === "bottom"
      bordered: true
      enabled: !root.busy
      foreground: root.foreground
      accent: root.accent
      fontSize: Style.font.caption
      onClicked: root.choose("bottom")
    }

    Item { width: leftEdge.implicitWidth; height: leftEdge.implicitHeight }
  }

  Flow {
    id: chips
    visible: root.mode !== "position"
    width: parent.width
    height: implicitHeight
    spacing: Style.space(6)

    Repeater {
      model: root.options || []

      Button {
        required property var modelData
        text: root.optionLabel(modelData)
        tooltipText: root.optionTip(modelData)
        selected: root.optionValue(modelData) === root.value
        bordered: true
        enabled: !root.busy
        foreground: root.foreground
        accent: root.accent
        fontSize: Style.font.caption
        background: root.mode === "swatch" ? root.swatchFill(root.optionSwatch(modelData)) : "transparent"
        onClicked: root.choose(root.optionValue(modelData))
      }
    }
  }
}
