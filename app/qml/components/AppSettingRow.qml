import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Flat, razor-crisp Omarchy settings row separated by 1px hairlines.
// Includes inline `?` (Ask Agent: explain & tune this exact setting) and `pin` (Bar Quick Menu).
Rectangle {
    id: root

    required property var itemData
    property string configId: ""
    property color brandAccent: Theme.accent
    property bool busy: false
    property bool pinned: false
    property bool highlighted: false
    property bool showBottomDivider: true

    signal valueCommitted(string key, string valueStr, string valueType, int occurrence)
    signal pinToggled(string key, bool shouldPin)
    signal explainRequested(string key, string label)

    readonly property string itemKey: String(itemData && itemData.key || "")
    readonly property string itemType: String(itemData && itemData.type || "string")
    readonly property int itemOccurrence: Number(itemData && itemData.occurrence || 0)
    readonly property bool isPresent: itemData ? itemData.present !== false : true
    readonly property bool isBool: itemType === "bool"
    readonly property bool isNumeric: itemType === "int" || itemType === "float"
    readonly property bool hasRange: isNumeric && itemData && typeof itemData.min === "number" && typeof itemData.max === "number" && itemData.max > itemData.min
    readonly property string controlKind: String(itemData && itemData.control || "")
    readonly property bool showChoice: controlKind === "position" || controlKind === "swatch" || controlKind === "segmented"
    readonly property bool showToggle: controlKind === "toggle" || (controlKind === "" && isBool)
    readonly property bool showSlider: !showChoice && (controlKind === "slider" || (controlKind === "" && hasRange))
    readonly property bool showDropdown: !showChoice && (controlKind === "dropdown" || (controlKind === "" && itemType === "select" && ((itemData && itemData.options) && typeof (itemData && itemData.options).length === "number" && typeof (itemData && itemData.options) !== "string") && itemData.options.length > 0))
    readonly property bool showText: !showToggle && !showSlider && !showChoice && !showDropdown
    readonly property real numericStep: (itemData && typeof itemData.step === "number" && itemData.step > 0) ? itemData.step : (itemType === "float" ? 0.1 : 1)

    property real liveNumeric: isNumeric ? Number(itemData && itemData.value || 0) : 0
    property string draftText: String(itemData && itemData.value !== undefined && itemData.value !== null ? itemData.value : "")
    property bool textDirty: false

    onItemDataChanged: {
        if (isNumeric) liveNumeric = Number(itemData && itemData.value || 0)
        if (!textDirty) draftText = String(itemData && itemData.value !== undefined && itemData.value !== null ? itemData.value : "")
    }

    function fmtNum(v) {
        var n = Number(v)
        if (isNaN(n)) return String(v || "0")
        return itemType === "int" ? String(Math.round(n)) : String(Math.round(n * 1000) / 1000)
    }

    function nudge(delta) {
        var next = liveNumeric + delta
        if (typeof itemData.min === "number") next = Math.max(itemData.min, next)
        if (typeof itemData.max === "number") next = Math.min(itemData.max, next)
        next = itemType === "int" ? Math.round(next) : Math.round(next * 1000) / 1000
        liveNumeric = next
        root.valueCommitted(root.itemKey, fmtNum(next), root.itemType, root.itemOccurrence)
    }

    function optionValues() {
        var out = []
        var opts = (itemData && ((itemData.options) && typeof (itemData.options).length === "number" && typeof (itemData.options) !== "string")) ? itemData.options : []
        for (var i = 0; i < opts.length; i++) {
            out.push((opts[i] && typeof opts[i] === "object") ? String(opts[i].value) : String(opts[i]))
        }
        return out
    }

    function optionLabels() {
        var out = []
        var opts = (itemData && ((itemData.options) && typeof (itemData.options).length === "number" && typeof (itemData.options) !== "string")) ? itemData.options : []
        for (var i = 0; i < opts.length; i++) {
            var o = opts[i]
            out.push((o && typeof o === "object" && o.label !== undefined) ? String(o.label) : String(o))
        }
        return out
    }

    width: parent ? parent.width : 560
    implicitHeight: bodyCol.implicitHeight + 22
    color: highlighted
        ? Theme.withAlpha(Theme.accent, 0.12)
        : (rowHover.hovered ? Theme.withAlpha(Theme.lighterBg, 0.55) : "transparent")

    HoverHandler { id: rowHover }

    Rectangle {
        visible: root.highlighted
        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
        width: 2; color: Theme.accent
    }

    Rectangle {
        visible: root.showBottomDivider
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: 14; anchors.rightMargin: 14
        height: 1; color: Theme.border
    }

    Column {
        id: bodyCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 11
        spacing: 8

        RowLayout {
            width: parent.width
            spacing: 12

            Column {
                Layout.fillWidth: true
                spacing: 2

                Row {
                    spacing: 8
                    Text {
                        textFormat: Text.PlainText
                        text: String(root.itemData && root.itemData.label || root.itemKey)
                        color: Theme.fgBright
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Text {
                        visible: !root.isPresent
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.PlainText
                        text: (root.itemData && root.itemData.defaultSource === "omarchy") ? "[default]" : "[unset]"
                        color: Theme.fgMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: 10
                    }
                }

                Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: {
                        var desc = String(root.itemData && root.itemData.description || "").trim()
                        return desc !== "" ? (desc + "  ·  " + root.itemKey) : root.itemKey
                    }
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            // Inline controls when compact (toggle, dropdown, numeric readout, or segmented)
            AppChoiceField {
                visible: root.showChoice && root.controlKind !== "position"
                mode: root.controlKind
                options: root.itemData ? root.itemData.options : []
                value: String(root.itemData && root.itemData.value !== undefined && root.itemData.value !== null ? root.itemData.value : "")
                writeCurrent: !root.isPresent
                accent: Theme.accent
                busy: root.busy
                onPicked: function(tok) { root.valueCommitted(root.itemKey, tok, "string", root.itemOccurrence) }
            }

            // Dropdown selector (wheelEnabled: false so list scrolling never mutates settings)
            ComboBox {
                id: combo
                visible: root.showDropdown
                wheelEnabled: false
                implicitWidth: 210
                implicitHeight: 28
                enabled: !root.busy
                model: root.optionLabels()
                readonly property var rawVals: root.optionValues()
                currentIndex: {
                    var cur = String(root.itemData && root.itemData.value || "")
                    var idx = rawVals.indexOf(cur)
                    return idx >= 0 ? idx : 0
                }
                onActivated: function(idx) {
                    if (idx >= 0 && idx < rawVals.length) {
                        root.valueCommitted(root.itemKey, rawVals[idx], "string", root.itemOccurrence)
                    }
                }
                contentItem: Text {
                    leftPadding: 8; rightPadding: 24
                    text: combo.displayText; textFormat: Text.PlainText
                    color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 12
                    verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                }
                background: Rectangle {
                    radius: Theme.radiusSm; color: Theme.darkerBg
                    border.width: 1; border.color: combo.activeFocus ? Theme.accent : Theme.border
                }
                popup: Popup {
                    y: combo.height + 2; width: combo.width
                    implicitHeight: Math.min(contentItem.implicitHeight + 6, 260)
                    padding: 3
                    background: Rectangle {
                        radius: Theme.radius; color: Theme.darkBg
                        border.width: 1; border.color: Theme.borderStrong
                    }
                    contentItem: ListView {
                        clip: true; implicitHeight: contentHeight
                        model: combo.popup.visible ? combo.delegateModel : null
                        currentIndex: combo.highlightedIndex
                        ScrollIndicator.vertical: ScrollIndicator {}
                    }
                }
                delegate: ItemDelegate {
                    width: combo.width - 6; height: 28
                    highlighted: combo.highlightedIndex === index
                    contentItem: Text {
                        text: modelData; textFormat: Text.PlainText
                        color: highlighted ? Theme.onAccent : Theme.fg
                        font.family: Theme.fontFamily; font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                    }
                    background: Rectangle {
                        radius: Theme.radiusSm
                        color: highlighted ? Theme.accent : "transparent"
                    }
                }
            }

            // Toggle switch
            Rectangle {
                visible: root.showToggle
                readonly property bool checked: Boolean(root.itemData && root.itemData.value)
                width: 38; height: 20; radius: Theme.radius
                color: checked ? Theme.accent : Theme.darkerBg
                border.width: 1; border.color: checked ? Theme.accent : Theme.borderStrong

                Behavior on color { ColorAnimation { duration: 110 } }

                Rectangle {
                    width: 14; height: 14; radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.checked ? (parent.width - width - 3) : 3
                    color: parent.checked ? Theme.onAccent : Theme.fgMuted
                    Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var nextVal = !Boolean(root.itemData && root.itemData.value)
                        root.valueCommitted(root.itemKey, nextVal ? "true" : "false", "bool", root.itemOccurrence)
                    }
                }
            }

            // Numeric input for sliders
            TextField {
                id: numInput
                visible: root.showSlider
                enabled: !root.busy
                implicitWidth: 64; implicitHeight: 26
                horizontalAlignment: Text.AlignHCenter
                color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                background: Rectangle {
                    radius: Theme.radiusSm; color: Theme.darkerBg
                    border.width: 1; border.color: numInput.activeFocus ? Theme.accent : Theme.border
                }
                Binding {
                    target: numInput; property: "text"
                    when: !numInput.activeFocus
                    value: root.fmtNum(root.liveNumeric)
                }
                onEditingFinished: {
                    var parsed = Number(text.trim().replace(",", "."))
                    if (isNaN(parsed)) { text = root.fmtNum(root.liveNumeric); return }
                    if (typeof root.itemData.min === "number") parsed = Math.max(root.itemData.min, parsed)
                    if (typeof root.itemData.max === "number") parsed = Math.min(root.itemData.max, parsed)
                    parsed = root.itemType === "int" ? Math.round(parsed) : Math.round(parsed * 1000) / 1000
                    if (root.fmtNum(parsed) !== root.fmtNum(root.liveNumeric)) {
                        root.liveNumeric = parsed
                        root.valueCommitted(root.itemKey, root.fmtNum(parsed), root.itemType, root.itemOccurrence)
                    }
                }
            }

            // Subtle hover actions: Explain with Agent (`?`) & Pin to Bar
            Row {
                spacing: 4
                opacity: (rowHover.hovered || root.pinned) ? 1.0 : 0.35
                Behavior on opacity { NumberAnimation { duration: 100 } }

                Rectangle {
                    visible: root.configId !== ""
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: expMa.containsMouse ? Theme.lighterBg : "transparent"
                    Text {
                        anchors.centerIn: parent; textFormat: Text.PlainText
                        text: "?"; color: expMa.containsMouse ? Theme.accent : Theme.fgMuted
                        font.family: Theme.monoFamily; font.pixelSize: 12; font.bold: true
                    }
                    ToolTip.visible: expMa.containsMouse
                    ToolTip.text: "Ask Agent: explain & recommend value"
                    MouseArea {
                        id: expMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.explainRequested(root.itemKey, String(root.itemData && root.itemData.label || root.itemKey))
                    }
                }

                Rectangle {
                    visible: root.configId !== ""
                    width: 24; height: 24; radius: Theme.radiusSm
                    color: root.pinned ? Theme.withAlpha(Theme.accent, 0.16) : (pinMa.containsMouse ? Theme.lighterBg : "transparent")
                    Text {
                        anchors.centerIn: parent; textFormat: Text.PlainText
                        text: "\u{F0403}"
                        color: root.pinned ? Theme.accent : Theme.fgMuted
                        font.family: Theme.monoFamily; font.pixelSize: 12
                    }
                    ToolTip.visible: pinMa.containsMouse
                    ToolTip.text: root.pinned ? "Unpin from Bar Quick Menu" : "Pin to Bar Quick Menu"
                    MouseArea {
                        id: pinMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.pinToggled(root.itemKey, !root.pinned)
                    }
                }
            }
        }

        // Position pad (when 4-edge layout picker)
        AppChoiceField {
            visible: root.showChoice && root.controlKind === "position"
            mode: "position"
            options: root.itemData ? root.itemData.options : []
            value: String(root.itemData && root.itemData.value !== undefined && root.itemData.value !== null ? root.itemData.value : "")
            writeCurrent: !root.isPresent
            accent: Theme.accent
            busy: root.busy
            onPicked: function(tok) { root.valueCommitted(root.itemKey, tok, "string", root.itemOccurrence) }
        }

        // Slider row
        RowLayout {
            visible: root.showSlider
            width: parent.width
            spacing: 6

            Rectangle {
                width: 24; height: 24; radius: Theme.radiusSm
                color: minusMa.containsMouse ? Theme.lighterBg : Theme.darkerBg
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "−"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12 }
                MouseArea { id: minusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.nudge(-root.numericStep) }
            }

            AppValueSlider {
                Layout.fillWidth: true
                fillColor: Theme.accent
                value: Number(root.itemData && root.itemData.value || 0)
                minimum: root.hasRange ? Number(root.itemData.min) : 0
                maximum: root.hasRange ? Number(root.itemData.max) : 100
                step: root.numericStep
                integer: root.itemType === "int"
                onMoved: function(v) { root.liveNumeric = v }
                onReleased: function(v) {
                    var finalV = root.itemType === "int" ? Math.round(v) : Math.round(v * 1000) / 1000
                    root.liveNumeric = finalV
                    root.valueCommitted(root.itemKey, root.fmtNum(finalV), root.itemType, root.itemOccurrence)
                }
            }

            Rectangle {
                width: 24; height: 24; radius: Theme.radiusSm
                color: plusMa.containsMouse ? Theme.lighterBg : Theme.darkerBg
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "+"; color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12 }
                MouseArea { id: plusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.nudge(root.numericStep) }
            }
        }

        // Free-form text row
        RowLayout {
            visible: root.showText
            width: parent.width
            spacing: 6

            TextField {
                id: txtField
                Layout.fillWidth: true
                implicitHeight: 28
                text: root.draftText
                color: Theme.fg; font.family: Theme.monoFamily; font.pixelSize: 12
                enabled: !root.busy
                background: Rectangle {
                    radius: Theme.radiusSm; color: Theme.darkerBg
                    border.width: 1; border.color: txtField.activeFocus ? Theme.accent : Theme.border
                }
                onTextEdited: { root.draftText = text; root.textDirty = true }
                onAccepted: {
                    root.draftText = text; root.textDirty = false
                    root.valueCommitted(root.itemKey, text, root.itemType, root.itemOccurrence)
                }
            }

            Rectangle {
                visible: root.textDirty
                implicitWidth: saveLbl.implicitWidth + 16; implicitHeight: 28; radius: Theme.radiusSm
                color: Theme.accent
                Text { id: saveLbl; anchors.centerIn: parent; text: "Save"; color: Theme.onAccent; font.family: Theme.fontFamily; font.pixelSize: 11; font.bold: true }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !root.busy
                    onClicked: {
                        root.textDirty = false
                        root.valueCommitted(root.itemKey, root.draftText, root.itemType, root.itemOccurrence)
                    }
                }
            }
        }
    }
}
