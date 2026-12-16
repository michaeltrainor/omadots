import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

CursorSurface {
  id: root

  required property var itemData
  required property QtObject bar
  property color brandAccent: Commons.Color.accent
  property bool isCursor: false
  property bool busy: false
  property string saveLabel: "Save"
  property string notSetLabel: "Omarchy default · not overridden in file"
  property string notWrittenLabel: "Not written in this file"

  signal valueCommitted(string key, string valueStr, string valueType, int occurrence)
  signal editingFocusChanged(bool active)
  signal dropdownStateChanged(bool open)
  signal rowHovered(bool hovered)

  readonly property string itemKey: String(itemData && itemData.key || "")
  readonly property string itemType: String(itemData && itemData.type || "string")
  readonly property int itemOccurrence: Number(itemData && itemData.occurrence || 0)
  readonly property bool isPresent: itemData ? itemData.present !== false : true
  readonly property bool isBool: itemType === "bool"
  readonly property bool isSelect: itemType === "select" && Array.isArray(itemData && itemData.options) && itemData.options.length > 0
  readonly property bool isNumeric: itemType === "int" || itemType === "float"
  readonly property bool useSlider: isNumeric && Model.canUseSlider(itemData)
  readonly property string controlKind: String(itemData && itemData.control || "")
  readonly property string absenceLabel: (itemData && itemData.defaultSource === "omarchy") ? notSetLabel : notWrittenLabel
  readonly property bool showChoice: controlKind === "position" || controlKind === "swatch" || controlKind === "segmented"
  readonly property bool showToggle: controlKind === "toggle" || (controlKind === "" && isBool)
  readonly property bool showSlider: !showChoice && (controlKind === "slider" || (controlKind === "" && useSlider))
  readonly property bool showDropdown: !showChoice && (controlKind === "dropdown" || (controlKind === "" && isSelect))
  readonly property bool showText: !showToggle && !showSlider && !showChoice && !showDropdown
  readonly property real numericStep: Model.stepForItem(itemData)
  readonly property color fg: Commons.Color.popups.text
  readonly property color dimFg: Qt.darker(fg, 1.45)

  property real liveNumeric: isNumeric ? Number(itemData && itemData.value || 0) : 0
  property string draftText: (!isBool && !isSelect && !useSlider) ? String(itemData && itemData.value !== undefined && itemData.value !== null ? itemData.value : "") : ""
  property bool textDirty: false
  property bool _inputFocused: false
  property bool _dropdownOpen: false

  Component.onDestruction: {
    if (_inputFocused) {
      _inputFocused = false
      root.editingFocusChanged(false)
    }
    if (_dropdownOpen) {
      _dropdownOpen = false
      root.dropdownStateChanged(false)
    }
  }

  onItemDataChanged: {
    if (isNumeric) liveNumeric = Number(itemData && itemData.value || 0)
    if (!isBool && !isSelect && !useSlider && !textDirty) {
      draftText = String(itemData && itemData.value !== undefined && itemData.value !== null ? itemData.value : "")
    }
  }

  hasCursor: isCursor
  foreground: fg
  width: parent ? parent.width : Style.space(380)
  implicitHeight: innerCol.implicitHeight + Style.space(14)

  function commitTextDraft() {
    var val = draftText
    textDirty = false
    root.valueCommitted(root.itemKey, val, root.itemType, root.itemOccurrence)
  }

  function nudgeNumeric(delta) {
    var next = liveNumeric + delta
    if (typeof itemData.min === "number") next = Math.max(itemData.min, next)
    if (typeof itemData.max === "number") next = Math.min(itemData.max, next)
    if (itemType === "int") next = Math.round(next)
    else next = Math.round(next * 1000) / 1000
    liveNumeric = next
    draftText = Model.formatNumericValue(next, itemType)
    root.valueCommitted(root.itemKey, Model.formatNumericValue(next, itemType), root.itemType, root.itemOccurrence)
  }

  // PanelSlider commits a new value on every wheel notch. Scrolling the
  // panel while the pointer rests on a slider must move the list instead.
  function scrollEnclosingList(event) {
    var item = root.parent
    while (item) {
      if (item instanceof Flickable) {
        Commons.Util.wheelScroll(item, event, Style.spacing.popupRowHeight * 3)
        return
      }
      item = item.parent
    }
    event.accepted = true
  }

  function activateFromKeyboard() {
    if (showToggle) {
      var nextVal = !(itemData && itemData.value === true)
      root.valueCommitted(root.itemKey, nextVal ? "true" : "false", "bool", root.itemOccurrence)
    } else if (showChoice) {
      root.cycleChoice(1)
    } else if (showDropdown && selectLoader.item) {
      selectLoader.item.toggle()
    } else if (textLoader.item) {
      textLoader.item.focusInput()
    }
  }

  function cycleChoice(delta) {
    var opts = itemData && itemData.options ? itemData.options : []
    if (!opts.length) return
    var current = String(itemData.value)
    var idx = 0
    for (var i = 0; i < opts.length; i++) {
      var token = (opts[i] && typeof opts[i] === "object") ? String(opts[i].value) : String(opts[i])
      if (token === current) { idx = i; break }
    }
    var next = opts[(idx + delta + opts.length) % opts.length]
    var nextToken = (next && typeof next === "object") ? String(next.value) : String(next)
    root.valueCommitted(root.itemKey, nextToken, "string", root.itemOccurrence)
  }

  HoverHandler {
    onHoveredChanged: root.rowHovered(hovered)
  }

  Column {
    id: innerCol
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Style.space(7)
    spacing: Style.space(5)

    // Top row: label + inline control (switch for bool, readout for slider)
    RowLayout {
      width: parent.width
      spacing: Style.space(8)

      Column {
        Layout.fillWidth: true
        spacing: Style.space(1)

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: String(root.itemData && root.itemData.label || root.itemKey)
          color: root.isPresent ? root.fg : root.dimFg
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: root.isPresent
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: {
            var parts = [root.itemKey]
            var desc = String(root.itemData && root.itemData.description || "").trim()
            if (desc !== "") parts.push(desc)
            return parts.join(" · ")
          }
          color: root.dimFg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Text {
          visible: !root.isPresent
          textFormat: Text.PlainText
          width: parent.width
          text: root.absenceLabel
          color: root.dimFg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.italic: true
          elide: Text.ElideRight
        }
      }

      // Bool control on right
      ToggleSwitch {
        visible: root.showToggle
        checked: Boolean(root.itemData && root.itemData.value)
        busy: root.busy
        foreground: root.fg
        accent: root.brandAccent
        cursorRing: false
        onToggled: {
          var nextVal = !Boolean(root.itemData && root.itemData.value)
          root.valueCommitted(root.itemKey, nextVal ? "true" : "false", "bool", root.itemOccurrence)
        }
      }

      // Numeric slider readout badge on right
      BorderSurface {
        visible: root.showSlider
        implicitWidth: numReadout.implicitWidth + Style.space(10)
        implicitHeight: numReadout.implicitHeight + Style.space(4)
        radius: Style.cornerRadius
        color: Qt.rgba(root.brandAccent.r, root.brandAccent.g, root.brandAccent.b, 0.14)
        borderSpec: Border.controlSpec("normal", root.fg, root.brandAccent)

        Text {
          id: numReadout
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: Commons.I18n.formatNumber(root.liveNumeric, root.itemType === "float" ? 2 : 0)
          color: root.fg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }

    // Slider row (for numeric settings with min/max)
    ChoiceField {
      visible: root.showChoice
      width: parent.width
      mode: root.controlKind
      options: root.itemData ? root.itemData.options : []
      value: String(root.itemData && root.itemData.value !== undefined && root.itemData.value !== null ? root.itemData.value : "")
      writeCurrent: !root.isPresent
      foreground: root.fg
      accent: root.brandAccent
      busy: root.busy
      onPicked: function(token) {
        root.valueCommitted(root.itemKey, token, "string", root.itemOccurrence)
      }
    }

    RowLayout {
      visible: root.showSlider
      width: parent.width
      spacing: Style.space(6)

      PanelActionButton {
        iconText: "−"
        foreground: root.fg
        bordered: true
        enabled: !root.busy
        onClicked: root.nudgeNumeric(-root.numericStep)
      }

      Item {
        Layout.fillWidth: true
        implicitHeight: slider.implicitHeight

        PanelSlider {
          id: slider
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          bar: root.bar
          fillColor: root.brandAccent
          knobColor: root.brandAccent
          value: Number(root.itemData && root.itemData.value || 0)
          minimum: root.useSlider ? Number(root.itemData.min) : 0
          maximum: root.useSlider ? Number(root.itemData.max) : 100
          step: root.numericStep
          integer: root.itemType === "int"
          onMoved: function(v) { root.liveNumeric = v }
          onReleased: function(v) {
            var finalVal = root.itemType === "int" ? Math.round(v) : (Math.round(v * 1000) / 1000)
            root.liveNumeric = finalVal
            root.valueCommitted(root.itemKey, Model.formatNumericValue(finalVal, root.itemType), root.itemType, root.itemOccurrence)
          }
        }

        // Above the slider so the wheel never reaches it. No buttons, so a
        // press and drag still move the knob.
        MouseArea {
          anchors.fill: parent
          z: 1
          acceptedButtons: Qt.NoButton
          onWheel: function(wheel) { root.scrollEnclosingList(wheel) }
        }
      }

      PanelActionButton {
        iconText: "+"
        foreground: root.fg
        bordered: true
        enabled: !root.busy
        onClicked: root.nudgeNumeric(root.numericStep)
      }
    }

    // Dropdown row (for select/enum settings)
    Loader {
      id: selectLoader
      active: root.showDropdown
      visible: active
      width: parent.width
      sourceComponent: Dropdown {
        width: parent ? parent.width : Style.space(340)
        showLabel: false
        value: String(root.itemData && root.itemData.value || "")
        options: Model.sanitizeDropdownOptions(root.itemData ? root.itemData.options : [])
        foreground: root.fg
        onPopupOpenChanged: {
          if (root._dropdownOpen !== popupOpen) {
            root._dropdownOpen = popupOpen
            root.dropdownStateChanged(popupOpen)
          }
        }
        onChanged: function(val) {
          root.valueCommitted(root.itemKey, val, "string", root.itemOccurrence)
        }
      }
    }

    // Text or unconstrained number input row
    Loader {
      id: textLoader
      active: root.showText
      visible: active
      width: parent.width
      sourceComponent: RowLayout {
        width: parent ? parent.width : Style.space(340)
        spacing: Style.space(6)

        function focusInput() {
          valField.forceActiveFocus()
          valField.selectAll()
        }

        PanelActionButton {
          visible: root.isNumeric
          iconText: "−"
          foreground: root.fg
          bordered: true
          enabled: !root.busy
          onClicked: root.nudgeNumeric(-root.numericStep)
        }

        TextField {
          id: valField
          Layout.fillWidth: true
          text: root.draftText
          foreground: root.fg
          verticalPadding: Style.space(4)
          enabled: !root.busy
          onTextEdited: {
            root.draftText = text
            root.textDirty = true
          }
          onActiveFocusChanged: {
            if (root._inputFocused !== activeFocus) {
              root._inputFocused = activeFocus
              root.editingFocusChanged(activeFocus)
            }
          }
          onAccepted: {
            root.draftText = text
            root.commitTextDraft()
            valField.focus = false
          }
          Keys.onEscapePressed: function(event) {
            root.textDirty = false
            root.draftText = String(root.itemData && root.itemData.value !== undefined && root.itemData.value !== null ? root.itemData.value : "")
            valField.focus = false
            event.accepted = true
          }
        }

        PanelActionButton {
          visible: root.isNumeric
          iconText: "+"
          foreground: root.fg
          bordered: true
          enabled: !root.busy
          onClicked: root.nudgeNumeric(root.numericStep)
        }

        PanelActionButton {
          visible: root.textDirty
          iconText: "\u{F012C}" // md-check
          tooltipText: Model.sanitizePlain(root.saveLabel, 60)
          foreground: Commons.Color.accent
          bordered: true
          enabled: !root.busy
          onClicked: root.commitTextDraft()
        }
      }
    }
  }
}
