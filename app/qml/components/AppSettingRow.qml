import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root

    required property var itemData
    property string configId: ""
    property color brandAccent: Theme.accent
    property bool busy: false
    property bool pinned: false
    property bool highlighted: false

    signal valueCommitted(string key, string valueStr, string valueType, int occurrence)
    signal pinToggled(string key, bool shouldPin)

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
    readonly property bool showDropdown: !showChoice && (controlKind === "dropdown" || (controlKind === "" && itemType === "select" && Array.isArray(itemData && itemData.options) && itemData.options.length > 0))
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
        var opts = (itemData && Array.isArray(itemData.options)) ? itemData.options : []
        for (var i = 0; i < opts.length; i++) {
            out.push((opts[i] && typeof opts[i] === "object") ? String(opts[i].value) : String(opts[i]))
        }
        return out
    }

    function optionLabels() {
        var out = []
        var opts = (itemData && Array.isArray(itemData.options)) ? itemData.options : []
        for (var i = 0; i < opts.length; i++) {
            var o = opts[i]
            out.push((o && typeof o === "object" && o.label !== undefined) ? String(o.label) : String(o))
        }
        return out
    }

    width: parent ? parent.width : 500
    implicitHeight: bodyCol.implicitHeight + 24
    radius: 11
    color: highlighted
        ? Theme.withAlpha(root.brandAccent, 0.14)
        : (rowHover.hovered ? Theme.surfaceElevated : Theme.surface)
    border.width: 1
    border.color: highlighted
        ? root.brandAccent
        : (rowHover.hovered ? Theme.borderStrong : Theme.border)

    HoverHandler { id: rowHover }

    Column {
        id: bodyCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10

        RowLayout {
            width: parent.width
            spacing: 12

            Column {
                Layout.fillWidth: true
                spacing: 3

                Row {
                    spacing: 8
                    Text {
                        textFormat: Text.PlainText
                        text: String(root.itemData && root.itemData.label || root.itemKey)
                        color: Theme.fg
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Rectangle {
                        visible: !root.isPresent
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: defTxt.implicitWidth + 10
                        implicitHeight: 18
                        radius: 9
                        color: Theme.withAlpha(Theme.fgMuted, 0.14)
                        Text {
                            id: defTxt
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: (root.itemData && root.itemData.defaultSource === "omarchy") ? "Omarchy default" : "Default"
                            color: Theme.fgMuted
                            font.pixelSize: 10
                        }
                    }
                }

                Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    text: {
                        var desc = String(root.itemData && root.itemData.description || "").trim()
                        return desc !== "" ? (desc + "  ·  " + root.itemKey) : root.itemKey
                    }
                    color: Theme.fgMuted
                    font.pixelSize: 12
                }
            }

            // Pin to Omarchy Bar Quick Menu button
            Rectangle {
                visible: root.configId !== ""
                width: 28; height: 28; radius: 7
                color: root.pinned
                    ? Theme.withAlpha(root.brandAccent, 0.20)
                    : (pinMa.containsMouse ? Theme.surfaceHover : "transparent")
                border.width: root.pinned ? 1 : 0
                border.color: Theme.withAlpha(root.brandAccent, 0.5)

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: "\u{F0403}" // md-pin
                    color: root.pinned ? root.brandAccent : Theme.fgMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: 13
                }
                ToolTip.visible: pinMa.containsMouse
                ToolTip.text: root.pinned ? "Unpin from Bar Quick Menu" : "Pin to Bar Quick Menu"
                MouseArea {
                    id: pinMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pinToggled(root.itemKey, !root.pinned)
                }
            }

            // Toggle switch for bool settings
            Rectangle {
                visible: root.showToggle
                readonly property bool checked: Boolean(root.itemData && root.itemData.value)
                width: 44; height: 24; radius: 12
                color: checked ? root.brandAccent : Theme.borderStrong

                Behavior on color { ColorAnimation { duration: 130 } }

                Rectangle {
                    width: 18; height: 18; radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.checked ? (parent.width - width - 3) : 3
                    color: Theme.bg
                    Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var nextVal = !Boolean(root.itemData && root.itemData.value)
                        root.valueCommitted(root.itemKey, nextVal ? "true" : "false", "bool", root.itemOccurrence)
                    }
                }
            }

            // Editable numeric pill for slider settings
            TextField {
                id: numInput
                visible: root.showSlider
                enabled: !root.busy
                implicitWidth: 74
                implicitHeight: 30
                horizontalAlignment: Text.AlignHCenter
                color: Theme.fg
                font.family: Theme.monoFamily
                font.pixelSize: 12
                background: Rectangle {
                    radius: 7
                    color: Theme.bg
                    border.width: 1
                    border.color: numInput.activeFocus ? root.brandAccent : Theme.border
                }
                Binding {
                    target: numInput
                    property: "text"
                    when: !numInput.activeFocus
                    value: root.fmtNum(root.liveNumeric)
                }
                onEditingFinished: {
                    var parsed = Number(text.trim().replace(",", "."))
                    if (isNaN(parsed)) {
                        text = root.fmtNum(root.liveNumeric)
                        return
                    }
                    if (typeof root.itemData.min === "number") parsed = Math.max(root.itemData.min, parsed)
                    if (typeof root.itemData.max === "number") parsed = Math.min(root.itemData.max, parsed)
                    parsed = root.itemType === "int" ? Math.round(parsed) : Math.round(parsed * 1000) / 1000
                    if (root.fmtNum(parsed) !== root.fmtNum(root.liveNumeric)) {
                        root.liveNumeric = parsed
                        root.valueCommitted(root.itemKey, root.fmtNum(parsed), root.itemType, root.itemOccurrence)
                    }
                }
            }
        }

        // Choice picker (position pad, swatches, segmented strip)
        AppChoiceField {
            visible: root.showChoice
            width: parent.width
            mode: root.controlKind
            options: root.itemData ? root.itemData.options : []
            value: String(root.itemData && root.itemData.value !== undefined && root.itemData.value !== null ? root.itemData.value : "")
            writeCurrent: !root.isPresent
            accent: root.brandAccent
            busy: root.busy
            onPicked: function(tok) {
                root.valueCommitted(root.itemKey, tok, "string", root.itemOccurrence)
            }
        }

        // Scroll-safe slider row
        RowLayout {
            visible: root.showSlider
            width: parent.width
            spacing: 8

            Rectangle {
                width: 28; height: 28; radius: 7
                color: minusMa.containsMouse ? Theme.surfaceHover : Theme.bg
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "−"; color: Theme.fg; font.pixelSize: 14 }
                MouseArea { id: minusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.nudge(-root.numericStep) }
            }

            AppValueSlider {
                Layout.fillWidth: true
                fillColor: root.brandAccent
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
                width: 28; height: 28; radius: 7
                color: plusMa.containsMouse ? Theme.surfaceHover : Theme.bg
                border.width: 1; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "+"; color: Theme.fg; font.pixelSize: 14 }
                MouseArea { id: plusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !root.busy; onClicked: root.nudge(root.numericStep) }
            }
        }

        // Dropdown selector (wheelEnabled: false so list scrolling never mutates settings)
        ComboBox {
            id: combo
            visible: root.showDropdown
            wheelEnabled: false
            width: Math.min(parent.width, 340)
            implicitHeight: 34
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
                leftPadding: 10
                rightPadding: 28
                text: combo.displayText
                textFormat: Text.PlainText
                color: Theme.fg
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: 8
                color: Theme.bg
                border.width: 1
                border.color: combo.activeFocus ? root.brandAccent : Theme.border
            }
            popup: Popup {
                y: combo.height + 4
                width: combo.width
                implicitHeight: Math.min(contentItem.implicitHeight + 8, 280)
                padding: 4
                background: Rectangle {
                    radius: 9
                    color: Theme.surfaceElevated
                    border.width: 1
                    border.color: Theme.borderStrong
                }
                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    model: combo.popup.visible ? combo.delegateModel : null
                    currentIndex: combo.highlightedIndex
                    ScrollIndicator.vertical: ScrollIndicator {}
                }
            }
            delegate: ItemDelegate {
                width: combo.width - 8
                height: 32
                highlighted: combo.highlightedIndex === index
                contentItem: Text {
                    text: modelData
                    textFormat: Text.PlainText
                    color: highlighted ? Theme.fg : Theme.fgMuted
                    font.pixelSize: 13
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                background: Rectangle {
                    radius: 6
                    color: highlighted ? Theme.withAlpha(root.brandAccent, 0.22) : "transparent"
                }
            }
        }

        // Free-form text / unconstrained number editor
        RowLayout {
            visible: root.showText
            width: parent.width
            spacing: 8

            TextField {
                id: txtField
                Layout.fillWidth: true
                implicitHeight: 34
                text: root.draftText
                color: Theme.fg
                font.family: Theme.monoFamily
                font.pixelSize: 12
                enabled: !root.busy
                background: Rectangle {
                    radius: 8
                    color: Theme.bg
                    border.width: 1
                    border.color: txtField.activeFocus ? root.brandAccent : Theme.border
                }
                onTextEdited: {
                    root.draftText = text
                    root.textDirty = true
                }
                onAccepted: {
                    root.draftText = text
                    root.textDirty = false
                    root.valueCommitted(root.itemKey, text, root.itemType, root.itemOccurrence)
                }
            }

            Rectangle {
                visible: root.textDirty
                implicitWidth: saveLbl.implicitWidth + 20
                implicitHeight: 34
                radius: 8
                color: root.brandAccent
                Text {
                    id: saveLbl
                    anchors.centerIn: parent
                    text: "Save"
                    color: Theme.bg
                    font.pixelSize: 12
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: !root.busy
                    onClicked: {
                        root.textDirty = false
                        root.valueCommitted(root.itemKey, root.draftText, root.itemType, root.itemOccurrence)
                    }
                }
            }
        }
    }
}
