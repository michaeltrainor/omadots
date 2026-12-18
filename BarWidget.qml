import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Omadots v2.0 Companion Bar Plugin:
// Thin, zero-idle-overhead quick-access shortcut menu for Omarchy updates,
// pinned live settings, and instant deep-links into the standalone Omadots app.
Panel {
  id: root
  moduleName: "mtd3v.dotfiles"
  ipcTarget: "mtd3v.dotfiles"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Inspectable state
  property bool busy: false
  property bool updatesAvailable: false
  property string updateSummary: "Checking updates…"
  property string omarchyChannel: "stable"
  property int dirtyGitCount: 0
  property var pinnedItems: []

  // Toast feedback (Timer only runs while toastVisible is true)
  property string toastText: ""
  property bool toastIsError: false
  property bool toastVisible: false

  // Engine job queue (serialized, zero idle daemon)
  property var engineQueue: []
  property bool engineActive: false
  property string _pendingOp: ""
  property string _engineStdout: ""
  property string _engineStderr: ""
  property string _lastLabel: ""

  readonly property string enginePath: String(Qt.resolvedUrl("dotfiles_engine.py")).replace(/^file:\/\//, "")
  readonly property color fg: Commons.Color.popups.text
  readonly property color dimFg: Qt.darker(fg, 1.45)
  readonly property color urgentColor: bar ? bar.urgent : Commons.Color.urgent

  readonly property string safeTooltip: {
    if (root.opened) return ""
    var raw
    if (root.updatesAvailable) {
      raw = strings.t("tooltip.updates")
    } else if (root.dirtyGitCount > 0) {
      raw = strings.tn("tooltip.dirty", root.dirtyGitCount).arg(Commons.I18n.formatNumber(root.dirtyGitCount))
    } else {
      raw = strings.t("tooltip.idle")
    }
    return Model.sanitizePlain(raw, 120)
  }

  function showToast(msg, isErr) {
    root.toastText = Model.sanitizePlain(msg, 140)
    root.toastIsError = Boolean(isErr)
    root.toastVisible = true
    toastTimer.restart()
  }

  function launchApp(args) {
    root.close()
    var cmd = ["omadots"].concat(args || [])
    Quickshell.execDetached(cmd)
  }

  function runEngine(opName, args, labelHint) {
    var next = root.engineQueue ? root.engineQueue.slice() : []
    next.push({ op: opName, args: args, label: labelHint || "" })
    root.engineQueue = next
    root.busy = true
    root.pumpEngine()
  }

  function pumpEngine() {
    if (root.engineActive) return
    if (!root.engineQueue || root.engineQueue.length === 0) {
      root.busy = false
      return
    }
    var job = root.engineQueue[0]
    root.engineQueue = root.engineQueue.slice(1)
    root._pendingOp = job.op
    root._engineStdout = ""
    root._engineStderr = ""
    root._lastLabel = job.label || ""
    root.engineActive = true
    root.busy = true
    engineProc.command = ["python3", root.enginePath].concat(job.args)
    engineProc.running = true
  }

  function refreshQuickMenu() {
    runEngine("pins", ["pins"], "")
    runEngine("updates", ["updates-overview"], "")
  }

  function savePinnedSetting(configId, key, valStr, valType, occurrence) {
    runEngine("set", [
      "set",
      "--id", String(configId),
      "--key", String(key),
      "--value", String(valStr),
      "--type", String(valType || "string"),
      "--occurrence", String(occurrence || 0)
    ], String(key))
  }

  function handleEngineResult(op, exitCode, rawOut, rawErr) {
    var payload = Model.parseJsonSafe(rawOut)
    if (!payload || !payload.ok) {
      var errMsg = (payload && payload.error) ? String(payload.error) : (rawErr || "Command failed (" + exitCode + ")")
      root.showToast(strings.t("toast.error").arg(Model.sanitizePlain(errMsg, 100)), true)
      return
    }
    if (op === "pins") {
      root.pinnedItems = Array.isArray(payload.resolved) ? payload.resolved : []
    } else if (op === "updates") {
      root.updatesAvailable = Boolean(payload.updatesAvailable)
      root.updateSummary = Model.sanitizePlain(payload.updateSummary || "Up to date", 90)
      root.omarchyChannel = Model.sanitizePlain(payload.channel || "stable", 24)
    } else if (op === "set") {
      root.showToast(strings.t("toast.saved").arg(Model.sanitizePlain(payload.savedKey || root._lastLabel, 48)), false)
      runEngine("pins", ["pins"], "")
    }
  }

  onOpenedChanged: {
    if (opened) {
      root.refreshQuickMenu()
    } else {
      root.toastVisible = false
      toastTimer.stop()
    }
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Timer {
    id: toastTimer
    interval: 2800
    repeat: false
    running: false
    onTriggered: root.toastVisible = false
  }

  Process {
    id: engineProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._engineStdout = text
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._engineStderr = text
    }
    onExited: function(exitCode) {
      root.engineActive = false
      var op = root._pendingOp
      root._pendingOp = ""
      root.handleEngineResult(op, exitCode, root._engineStdout, root._engineStderr)
      root.pumpEngine()
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F062E}" // md-tune
    active: root.updatesAvailable || root.dirtyGitCount > 0
    dimmed: false
    tooltipText: root.safeTooltip

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.launchApp([])
      } else {
        root.toggle()
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(580))

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: mainCol.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: mainCol
        width: parent.width
        spacing: Style.space(10)

        // Hero Header + Quick App Launchers
        PanelHero {
          width: parent.width
          title: Model.sanitizePlain(strings.t("hero.title"), 40)
          meta: Model.sanitizePlain(
            root.updatesAvailable
              ? strings.t("hero.metaUpdates").arg(root.omarchyChannel)
              : strings.t("hero.metaReady").arg(root.omarchyChannel),
            80
          )
          foreground: root.fg
          iconComponent: Text {
            textFormat: Text.PlainText
            text: "\u{F062E}"
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.display
          }
          trailingControl: Row {
            spacing: Style.space(4)

            PanelActionButton {
              iconText: "\u{F0674}" // md-auto_fix (Ask Omarchy Agent)
              tooltipText: Model.sanitizePlain(strings.t("action.askAgent"), 60)
              foreground: Commons.Color.accent
              bordered: true
              onClicked: root.launchApp(["--ask-agent"])
            }
            PanelActionButton {
              iconText: "\u{F0450}" // md-refresh
              tooltipText: Model.sanitizePlain(strings.t("action.refresh"), 60)
              foreground: root.fg
              enabled: !root.busy
              onClicked: root.refreshQuickMenu()
            }
            PanelActionButton {
              iconText: "\u{F03CC}" // md-open_in_new (Open full app)
              tooltipText: Model.sanitizePlain(strings.t("action.openApp"), 60)
              foreground: root.fg
              bordered: true
              onClicked: root.launchApp([])
            }
          }
        }

        // System Updates & Quick Operations Card
        BorderSurface {
          width: parent.width
          implicitHeight: opsCol.implicitHeight + Style.space(14)
          radius: Style.cornerRadius
          color: Style.normalFillFor(root.fg, root.updatesAvailable ? root.urgentColor : Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", root.fg, root.updatesAvailable ? root.urgentColor : Commons.Color.accent)

          Column {
            id: opsCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            PanelSectionHeader {
              text: strings.t("section.quickOps")
              foreground: root.fg
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              elide: Text.ElideRight
              text: root.updateSummary
              color: root.updatesAvailable ? root.urgentColor : root.dimFg
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: root.updatesAvailable
            }

            Flow {
              width: parent.width
              spacing: Style.space(6)

              Button {
                iconText: "\u{F06B0}" // md-update
                text: Model.sanitizePlain(strings.t("action.updateNow"), 30)
                foreground: root.fg
                selected: root.updatesAvailable
                bordered: true
                onClicked: root.launchApp(["--run-update"])
              }
              Button {
                iconText: "\u{F0100}" // md-camera / snapshot
                text: Model.sanitizePlain(strings.t("action.updatesHub"), 30)
                foreground: root.fg
                bordered: true
                onClicked: root.launchApp(["--page", "updates"])
              }
              Button {
                iconText: "\u{F02E9}" // md-image / wallpaper
                text: Model.sanitizePlain(strings.t("action.nextWallpaper"), 30)
                foreground: root.fg
                bordered: true
                onClicked: Quickshell.execDetached(["omarchy", "theme", "bg", "next"])
              }
            }
          }
        }

        // Pinned Quick Settings (live synced from standalone Omadots app)
        PanelSectionHeader {
          text: strings.t("section.pinned")
          foreground: root.fg
        }

        Text {
          visible: root.pinnedItems.length === 0 && !root.busy
          width: parent.width
          wrapMode: Text.Wrap
          textFormat: Text.PlainText
          text: strings.t("pinned.empty")
          color: root.dimFg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Flickable {
          visible: root.pinnedItems.length > 0
          width: parent.width
          height: Math.min(pinnedCol.implicitHeight, Style.space(260))
          contentWidth: width
          contentHeight: pinnedCol.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height
          ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

          Column {
            id: pinnedCol
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: root.pinnedItems

              SettingRow {
                required property var modelData
                width: pinnedCol.width
                bar: root.bar
                itemData: modelData.item
                brandAccent: modelData.brandColor ? Qt.color(String(modelData.brandColor)) : Commons.Color.accent
                busy: root.busy
                saveLabel: strings.t("item.save")
                notSetLabel: strings.t("item.notSet")
                notWrittenLabel: strings.t("item.notWritten")
                onValueCommitted: function(k, v, t, occ) {
                  root.savePinnedSetting(modelData.configId, k, v, t, occ)
                }
              }
            }
          }
        }

        PanelSeparator { foreground: root.fg }

        // Deep-link Shortcuts to Standalone App Sections
        Flow {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { label: "Appearance", args: ["--config", "omarchy-appearance"] },
              { label: "Performance", args: ["--config", "omarchy-performance"] },
              { label: "Hyprland", args: ["--config", "hyprland-look"] },
              { label: "Discover", args: ["--page", "discover"] },
              { label: "Bundles", args: ["--page", "bundles"] }
            ]

            Button {
              required property var modelData
              text: Model.sanitizePlain(modelData.label, 24)
              foreground: root.fg
              bordered: true
              fontSize: Style.font.caption
              onClicked: root.launchApp(modelData.args)
            }
          }
        }

        // Primary Full App Launch Footer
        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Button {
            Layout.fillWidth: true
            iconText: "\u{F062E}"
            text: Model.sanitizePlain(strings.t("action.openApp"), 40)
            foreground: root.fg
            selected: true
            bordered: true
            onClicked: root.launchApp([])
          }

          Button {
            iconText: "\u{F0674}"
            text: Model.sanitizePlain(strings.t("action.askAgent"), 30)
            foreground: Commons.Color.accent
            bordered: true
            onClicked: root.launchApp(["--ask-agent"])
          }
        }

        // Toast bar
        Rectangle {
          visible: root.toastVisible
          width: parent.width
          implicitHeight: toastLbl.implicitHeight + Style.space(10)
          radius: Style.cornerRadius
          color: root.toastIsError
            ? Qt.rgba(root.urgentColor.r, root.urgentColor.g, root.urgentColor.b, 0.22)
            : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.20)
          border.width: 1
          border.color: root.toastIsError ? root.urgentColor : Commons.Color.accent

          Text {
            id: toastLbl
            anchors.fill: parent
            anchors.margins: Style.space(5)
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: root.toastText
            color: root.fg
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
      }
    }
  }
}
