import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  moduleName: "mtd3v.dotfiles"
  ipcTarget: "mtd3v.dotfiles"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Public/inspectable state (also overridable via `omarchy agent look plugin --set ...`)
  property int configCount: 0
  property int dirtyGitCount: 0
  property bool hasDirtyGit: dirtyGitCount > 0
  property bool showCountBadge: false
  property bool busy: false

  // Navigation & data state
  property string viewMode: "list" // "list" | "config"
  property var configs: []
  property string registryPath: ""
  property var currentConfig: null
  property var currentSections: []
  property var currentBackups: []
  property var currentGit: ({ tracked: false })
  property bool showAllRaw: false
  property string listQuery: ""
  property string settingsQuery: ""
  property int listCursor: 0
  property bool cursorActive: false

  // Inline drawers
  property bool addDrawerOpen: false
  property bool discoverDrawerOpen: false
  property bool backupsDrawerOpen: false
  property bool gitDrawerOpen: false
  property bool addKeyDrawerOpen: false

  // Local discovery & Omarchy Agent state
  property var discoveredCandidates: []
  property bool discoverLoaded: false
  property bool agentAvailable: true

  // Focus/key-routing guards
  property int focusedInputs: 0
  property int openDropdowns: 0

  // Toast feedback (Timer only runs while toastVisible is true — never idle)
  property string toastText: ""
  property bool toastIsError: false
  property bool toastVisible: false

  // Pending engine invocation bookkeeping. Later calls wait; they are not dropped.
  property var engineQueue: []
  property bool engineActive: false
  property string _pendingOp: ""
  property string _engineStdout: ""
  property string _engineStderr: ""
  property string _lastSavedLabel: ""
  property bool commitAllArmed: false
  property string commitAllMessage: ""

  readonly property string enginePath: String(Qt.resolvedUrl("dotfiles_engine.py")).replace(/^file:\/\//, "")
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property color fg: Commons.Color.popups.text
  readonly property color dimFg: Qt.darker(fg, 1.45)
  readonly property color urgentColor: bar ? bar.urgent : Commons.Color.urgent
  readonly property var filteredConfigs: Model.filterConfigs(configs, listQuery)
  readonly property var categorizedConfigRows: Model.flattenCategorizedConfigs(filteredConfigs)
  readonly property var flatSettingRows: Model.flattenFilteredRows(currentSections, settingsQuery)
  readonly property color currentBrandColor: {
    var c = currentConfig && currentConfig.brandColor ? String(currentConfig.brandColor) : ""
    return c !== "" ? Qt.color(c) : Commons.Color.accent
  }

  function brandColorFor(cfg) {
    var c = cfg && cfg.brandColor ? String(cfg.brandColor) : ""
    return c !== "" ? Qt.color(c) : Commons.Color.accent
  }

  readonly property string barLabel: {
    var glyph = "\u{F062E}" // md-tune
    if (root.vertical || !root.showCountBadge || root.configCount <= 0) return glyph
    return glyph + " " + Commons.I18n.formatNumber(root.configCount)
  }

  readonly property string safeTooltip: {
    if (root.opened) return ""
    var raw
    if (root.configCount <= 0) {
      raw = strings.t("tooltip.idle")
    } else if (root.hasDirtyGit) {
      raw = strings.tn("tooltip.summaryDirty", root.configCount).arg(Commons.I18n.formatNumber(root.configCount))
    } else {
      raw = strings.tn("tooltip.summary", root.configCount).arg(Commons.I18n.formatNumber(root.configCount))
    }
    return Model.sanitizePlain(raw, 120)
  }

  function showToast(msg, isErr) {
    root.toastText = Model.sanitizePlain(msg, 160)
    root.toastIsError = Boolean(isErr)
    root.toastVisible = true
    toastTimer.restart()
  }

  function formatBackupTime(isoStr) {
    if (!isoStr) return ""
    var dt = new Date(isoStr)
    if (isNaN(dt.getTime())) return ""
    var loc = Qt.locale(Commons.I18n.formatLocale)
    return dt.toLocaleString(loc, Locale.ShortFormat)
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
    root._lastSavedLabel = job.label || ""
    root.engineActive = true
    root.busy = true
    engineProc.command = ["python3", root.enginePath].concat(job.args)
    engineProc.running = true
  }

  function refreshList() {
    runEngine("list", ["list"], "")
  }

  function openConfigById(cfgId, includeAll) {
    root.backupsDrawerOpen = false
    root.gitDrawerOpen = false
    root.addKeyDrawerOpen = false
    root.settingsQuery = ""
    root.showAllRaw = Boolean(includeAll)
    var args = ["inspect", "--id", String(cfgId)]
    if (root.showAllRaw) args.push("--all")
    runEngine("inspect", args, "")
  }

  function toggleAllRaw() {
    if (!root.currentConfig) return
    root.openConfigById(root.currentConfig.id, !root.showAllRaw)
  }

  function saveSetting(key, valueStr, valueType, occurrence) {
    if (!root.currentConfig) return
    var args = [
      "set",
      "--id", String(root.currentConfig.id),
      "--key", String(key),
      "--value", String(valueStr),
      "--type", String(valueType || "string"),
      "--occurrence", String(occurrence || 0)
    ]
    if (root.showAllRaw) args.push("--all")
    runEngine("set", args, String(key))
  }

  function restoreBackup(backupName) {
    if (!root.currentConfig) return
    var args = ["restore", "--id", String(root.currentConfig.id)]
    if (backupName) {
      args.push("--backup")
      args.push(String(backupName))
    }
    if (root.showAllRaw) args.push("--all")
    runEngine("restore", args, backupName || "latest")
  }

  function reloadCurrentConfig() {
    if (!root.currentConfig) return
    runEngine("reload", ["reload", "--id", String(root.currentConfig.id)], String(root.currentConfig.name || ""))
  }

  function commitCurrentGit(message, scope) {
    if (!root.currentConfig) return
    runEngine("git-commit", [
      "git-commit",
      "--id", String(root.currentConfig.id),
      "--message", String(message),
      "--scope", String(scope || "file")
    ], "")
  }

  function addDotfile(pathStr, nameStr, fmtStr, reloadStr) {
    var args = ["add", "--path", String(pathStr || "").trim(), "--format", String(fmtStr || "auto")]
    if (nameStr && nameStr.trim() !== "") {
      args.push("--name")
      args.push(nameStr.trim())
    }
    if (reloadStr && reloadStr.trim() !== "") {
      args.push("--reload")
      args.push(reloadStr.trim())
    }
    runEngine("add", args, nameStr || pathStr)
  }

  function removeDotfile(cfgId, cfgName) {
    runEngine("remove", ["remove", "--id", String(cfgId)], cfgName || cfgId)
  }

  function openRawFile(filePath) {
    if (!filePath) return
    root.close()
    Quickshell.execDetached(["omarchy-launch-editor", String(filePath)])
  }

  function openRegistryEditor() {
    runEngine("init-registry", ["init-registry"], "")
  }

  function refreshDiscover() {
    runEngine("discover", ["discover"], "")
  }

  function toggleDiscoverDrawer() {
    root.discoverDrawerOpen = !root.discoverDrawerOpen
    if (root.discoverDrawerOpen) {
      root.addDrawerOpen = false
      root.refreshDiscover()
    }
  }

  function launchAgentDiscover() {
    runEngine("agent-prompt", ["agent-prompt", "--mode", "discover"], "")
  }

  function launchAgentAnalyze(cfgId, cfgPath, labelHint) {
    var args = ["agent-prompt", "--mode", "analyze"]
    if (cfgId && String(cfgId).trim() !== "") {
      args.push("--id")
      args.push(String(cfgId).trim())
    } else if (cfgPath && String(cfgPath).trim() !== "") {
      args.push("--path")
      args.push(String(cfgPath).trim())
    } else {
      return
    }
    runEngine("agent-prompt", args, labelHint || cfgId || cfgPath)
  }

  function applyListPayload(payload) {
    var list = Array.isArray(payload.configs) ? payload.configs : []
    root.configs = list
    root.configCount = list.length
    if (payload.registryPath) root.registryPath = String(payload.registryPath)
    var dirty = 0
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].git && list[i].git.dirty) dirty++
    }
    root.dirtyGitCount = dirty
    if (root.listCursor >= root.filteredConfigs.length) {
      root.listCursor = Math.max(0, root.filteredConfigs.length - 1)
    }
  }

  function applyInspectPayload(payload) {
    root.currentConfig = payload.config || null
    root.currentSections = Array.isArray(payload.sections) ? payload.sections : []
    root.currentBackups = Array.isArray(payload.backups) ? payload.backups : []
    root.currentGit = payload.git || ({ tracked: false })
    root.showAllRaw = Boolean(payload.config && payload.config.showingAll)
    root.focusedInputs = 0
    root.openDropdowns = 0
    root.viewMode = "config"
    if (panel.loadedContent && panel.loadedContent.settingsFlick) {
      panel.loadedContent.settingsFlick.contentY = 0
    }
  }

  function handleEngineResult(op, exitCode, rawOut, rawErr) {
    var payload = Model.parseJsonSafe(rawOut)
    if (!payload || !payload.ok) {
      var errMsg = (payload && payload.error) ? String(payload.error) : (rawErr || "Command failed (" + exitCode + ")")
      root.showToast(strings.t("toast.error").arg(Model.sanitizePlain(errMsg, 120)), true)
      return
    }

    if (op === "list") {
      applyListPayload(payload)
    } else if (op === "inspect") {
      applyInspectPayload(payload)
    } else if (op === "set") {
      applyInspectPayload(payload)
      root.addKeyDrawerOpen = false
      root.showToast(strings.t("toast.saved").arg(Model.sanitizePlain(payload.savedKey || root._lastSavedLabel, 60)), false)
    } else if (op === "restore") {
      applyInspectPayload(payload)
      root.showToast(strings.t("toast.restored").arg(Model.sanitizePlain(payload.restored || "", 40)), false)
    } else if (op === "reload") {
      root.showToast(strings.t("toast.reloaded").arg(Model.sanitizePlain(root._lastSavedLabel, 60)), false)
    } else if (op === "git-commit") {
      root.currentGit = payload.git || root.currentGit
      root.showToast(strings.t("toast.committed").arg(Model.sanitizePlain(payload.commit || "HEAD", 20)), false)
    } else if (op === "add") {
      if (payload.list) applyListPayload(payload.list)
      root.addDrawerOpen = false
      root.showToast(strings.t("toast.added").arg(Model.sanitizePlain(root._lastSavedLabel, 60)), false)
      if (payload.id) root.openConfigById(payload.id, false)
    } else if (op === "remove") {
      if (payload.list) applyListPayload(payload.list)
      root.showToast(strings.t("toast.removed").arg(Model.sanitizePlain(root._lastSavedLabel, 60)), false)
    } else if (op === "init-registry") {
      if (payload.registryPath) {
        root.registryPath = String(payload.registryPath)
        root.openRawFile(root.registryPath)
      }
    } else if (op === "discover") {
      root.discoveredCandidates = Array.isArray(payload.candidates) ? payload.candidates : []
      root.discoverLoaded = true
      root.agentAvailable = payload.agentAvailable !== false
    } else if (op === "agent-prompt") {
      if (Array.isArray(payload.command) && payload.command.length > 0) {
        root.close()
        Quickshell.execDetached(payload.command)
      }
    }
  }

  function moveListCursor(dy) {
    if (root.viewMode !== "list" || root.filteredConfigs.length === 0) return
    if (!root.cursorActive) {
      root.cursorActive = true
      root.listCursor = dy > 0 ? 0 : root.filteredConfigs.length - 1
      return
    }
    root.listCursor = Math.max(0, Math.min(root.filteredConfigs.length - 1, root.listCursor + dy))
  }

  function activateListCursor() {
    if (root.viewMode !== "list" || root.filteredConfigs.length === 0) return
    var idx = Math.max(0, Math.min(root.listCursor, root.filteredConfigs.length - 1))
    var cfg = root.filteredConfigs[idx]
    if (cfg) root.openConfigById(cfg.id, false)
  }

  function goBackToList() {
    root.viewMode = "list"
    root.showAllRaw = false
    root.backupsDrawerOpen = false
    root.gitDrawerOpen = false
    root.addKeyDrawerOpen = false
    root.refreshList()
    Qt.callLater(function() {
      if (panel.loadedContent) panel.loadedContent.forceActiveFocus()
    })
  }

  onGitDrawerOpenChanged: {
    if (!gitDrawerOpen) commitAllArmed = false
  }

  onOpenedChanged: {
    if (opened) {
      root.cursorActive = false
      root.listCursor = 0
      root.focusedInputs = 0
      root.openDropdowns = 0
      if (root.viewMode === "config" && root.currentConfig) {
        root.openConfigById(root.currentConfig.id, root.showAllRaw)
      } else {
        root.viewMode = "list"
        root.refreshList()
      }
      Qt.callLater(function() {
        if (panel.loadedContent) panel.loadedContent.forceActiveFocus()
      })
    } else {
      root.addDrawerOpen = false
      root.discoverDrawerOpen = false
      root.backupsDrawerOpen = false
      root.gitDrawerOpen = false
      root.addKeyDrawerOpen = false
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
    interval: 3200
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
    text: root.barLabel
    active: root.hasDirtyGit
    dimmed: false
    tooltipText: root.safeTooltip

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.currentConfig && root.currentConfig.path) {
          root.openRawFile(root.currentConfig.path)
        } else {
          root.openRegistryEditor()
        }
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
    contentWidth: panel.fittedContentWidth(Style.space(440))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(620))

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias settingsFlick: settingsFlick
      anchors.fill: parent
      implicitHeight: mainColumn.implicitHeight
      blocked: root.focusedInputs > 0 || root.openDropdowns > 0

      onMoveRequested: function(dx, dy) {
        if (root.viewMode === "list") {
          if (dy !== 0) root.moveListCursor(dy)
          else if (dx > 0) root.activateListCursor()
        } else if (root.viewMode === "config" && dx < 0) {
          root.goBackToList()
        }
      }
      onActivateRequested: {
        if (root.viewMode === "list") root.activateListCursor()
      }
      onCloseRequested: {
        if (root.commitAllArmed) {
          root.commitAllArmed = false
        } else if (root.addDrawerOpen || root.discoverDrawerOpen) {
          root.addDrawerOpen = false
          root.discoverDrawerOpen = false
        } else if (root.backupsDrawerOpen || root.gitDrawerOpen || root.addKeyDrawerOpen) {
          root.backupsDrawerOpen = false
          root.gitDrawerOpen = false
          root.addKeyDrawerOpen = false
        } else if (root.viewMode === "config") {
          root.goBackToList()
        } else {
          root.close()
        }
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        var k = t.toLowerCase()
        if (root.viewMode === "list") {
          if (k === "a") root.addDrawerOpen = !root.addDrawerOpen
          else if (k === "r") root.refreshList()
          else if (t === "/") listSearchField.forceActiveFocus()
        } else if (root.viewMode === "config") {
          if (k === "b") { root.backupsDrawerOpen = !root.backupsDrawerOpen; root.gitDrawerOpen = false; root.addKeyDrawerOpen = false }
          else if (k === "g") {
            root.gitDrawerOpen = !root.gitDrawerOpen
            root.commitAllArmed = false
            root.backupsDrawerOpen = false
            root.addKeyDrawerOpen = false
          }
          else if (k === "o" && root.currentConfig) root.openRawFile(root.currentConfig.path)
          else if (k === "r" && root.currentConfig && root.currentConfig.reload) root.reloadCurrentConfig()
          else if (t === "/") settingsSearchField.forceActiveFocus()
        }
      }

      Column {
        id: mainColumn
        width: parent.width
        spacing: Style.space(10)

        // =================================================================
        // VIEW 1: BRANDED APP SETTINGS LIBRARY
        // =================================================================
        Column {
          visible: root.viewMode === "list"
          width: parent.width
          spacing: Style.space(10)

          PanelHero {
            width: parent.width
            title: Model.sanitizePlain(strings.t("hero.title"), 60)
            meta: {
              if (root.busy && root.configs.length === 0) return Model.sanitizePlain(strings.t("hero.loading"), 60)
              if (root.dirtyGitCount > 0) {
                return Model.sanitizePlain(
                  strings.tn("hero.metaDirty", root.configCount)
                    .arg(Commons.I18n.formatNumber(root.configCount))
                    .arg(Commons.I18n.formatNumber(root.dirtyGitCount)),
                  80
                )
              }
              return Model.sanitizePlain(
                strings.tn("hero.metaCount", root.configCount).arg(Commons.I18n.formatNumber(root.configCount)),
                80
              )
            }
            foreground: root.fg
            iconComponent: Text {
              textFormat: Text.PlainText
              text: "\u{F062E}" // md-tune
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.display
            }
            trailingControl: Row {
              spacing: Style.space(4)

              PanelActionButton {
                iconText: "\u{F0674}" // md-auto_fix (discover & agent)
                tooltipText: Model.sanitizePlain(strings.t("action.discover"), 60)
                foreground: root.discoverDrawerOpen ? Commons.Color.accent : root.fg
                bordered: root.discoverDrawerOpen
                onClicked: root.toggleDiscoverDrawer()
              }
              PanelActionButton {
                iconText: "\u{F0415}" // md-plus
                tooltipText: Model.sanitizePlain(strings.t("action.add"), 60)
                foreground: root.fg
                bordered: root.addDrawerOpen
                onClicked: {
                  root.addDrawerOpen = !root.addDrawerOpen
                  if (root.addDrawerOpen) root.discoverDrawerOpen = false
                }
              }
              PanelActionButton {
                iconText: "\u{F0450}" // md-refresh
                tooltipText: Model.sanitizePlain(strings.t("action.refresh"), 60)
                foreground: root.fg
                enabled: !root.busy
                onClicked: {
                  root.refreshList()
                  if (root.discoverDrawerOpen) root.refreshDiscover()
                }
              }
            }
          }

          // Inline Discover & Omarchy Agent drawer
          BorderSurface {
            visible: root.discoverDrawerOpen
            width: parent.width
            implicitHeight: discoverCol.implicitHeight + Style.space(16)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.fg, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.fg, Commons.Color.accent)

            Column {
              id: discoverCol
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(6)

              RowLayout {
                width: parent.width
                spacing: Style.space(6)

                PanelSectionHeader {
                  Layout.fillWidth: true
                  text: strings.t("discover.title")
                  foreground: root.fg
                }

                Button {
                  visible: root.agentAvailable
                  iconText: "\u{F0674}" // md-auto_fix
                  text: Model.sanitizePlain(strings.t("action.scanAgent"), 40)
                  foreground: root.fg
                  selected: true
                  bordered: true
                  enabled: !root.busy
                  onClicked: root.launchAgentDiscover()
                }
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                text: Model.sanitizePlain(strings.t("discover.subtitle"), 160)
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Text {
                visible: !root.discoverLoaded && root.busy
                width: parent.width
                textFormat: Text.PlainText
                text: Model.sanitizePlain(strings.t("discover.scanning"), 80)
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Text {
                visible: root.discoverLoaded && root.discoveredCandidates.length === 0
                width: parent.width
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                text: Model.sanitizePlain(strings.t("discover.empty"), 180)
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Flickable {
                visible: root.discoveredCandidates.length > 0
                width: parent.width
                height: Math.min(discoverListCol.implicitHeight, Style.space(200))
                contentWidth: width
                contentHeight: discoverListCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                  id: discoverListCol
                  width: parent.width
                  spacing: Style.space(4)

                  Repeater {
                    model: root.discoveredCandidates

                    delegate: Rectangle {
                      id: candRow
                      required property var modelData
                      width: discoverListCol.width
                      implicitHeight: candInner.implicitHeight + Style.space(10)
                      radius: Style.cornerRadius
                      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
                      border.width: 1
                      border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)

                      RowLayout {
                        id: candInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Style.space(8)
                        anchors.rightMargin: Style.space(6)
                        spacing: Style.space(6)

                        Column {
                          Layout.fillWidth: true
                          spacing: Style.space(1)

                          Row {
                            spacing: Style.space(6)
                            Text {
                              textFormat: Text.PlainText
                              text: Model.sanitizePlain(candRow.modelData.name || "", 40)
                              color: root.fg
                              font.family: Style.font.family
                              font.pixelSize: Style.font.body
                              font.bold: true
                            }
                            Text {
                              textFormat: Text.PlainText
                              text: Model.formatBadge(candRow.modelData.format)
                              color: Commons.Color.accent
                              font.family: Style.font.family
                              font.pixelSize: Style.font.caption
                              font.bold: true
                              anchors.verticalCenter: parent.verticalCenter
                            }
                          }

                          Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            elide: Text.ElideMiddle
                            text: Model.sanitizePlain(
                              String(candRow.modelData.displayPath || "") + " · " +
                              strings.tn("discover.keysCount", Number(candRow.modelData.settingCount || 0))
                                .arg(Commons.I18n.formatNumber(Number(candRow.modelData.settingCount || 0))),
                              90
                            )
                            color: root.dimFg
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                          }
                        }

                        PanelActionButton {
                          visible: root.agentAvailable
                          iconText: "\u{F0674}" // md-auto_fix
                          tooltipText: Model.sanitizePlain(strings.t("action.analyzeAgent"), 80)
                          foreground: Commons.Color.accent
                          enabled: !root.busy
                          onClicked: root.launchAgentAnalyze("", candRow.modelData.path, candRow.modelData.name)
                        }

                        PanelActionButton {
                          iconText: "\u{F0415}" // md-plus
                          tooltipText: Model.sanitizePlain(strings.t("action.addQuick"), 60)
                          foreground: root.fg
                          enabled: !root.busy
                          onClicked: {
                            root.discoverDrawerOpen = false
                            root.addDotfile(candRow.modelData.path, candRow.modelData.name, candRow.modelData.format, "")
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          // Inline Add Dotfile drawer
          BorderSurface {
            visible: root.addDrawerOpen
            width: parent.width
            implicitHeight: addDrawerCol.implicitHeight + Style.space(16)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.fg, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.fg, Commons.Color.accent)

            Column {
              id: addDrawerCol
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(6)

              PanelSectionHeader {
                text: strings.t("add.title")
                foreground: root.fg
              }

              TextField {
                id: addPathField
                width: parent.width
                placeholderText: strings.t("add.pathPlaceholder")
                foreground: root.fg
                verticalPadding: Style.space(4)
                onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                Keys.onEscapePressed: { addPathField.focus = false; root.addDrawerOpen = false }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(6)

                TextField {
                  id: addNameField
                  Layout.fillWidth: true
                  placeholderText: strings.t("add.namePlaceholder")
                  foreground: root.fg
                  verticalPadding: Style.space(4)
                  onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                  Keys.onEscapePressed: { addNameField.focus = false; root.addDrawerOpen = false }
                }

                Dropdown {
                  id: addFmtDrop
                  Layout.preferredWidth: Style.space(116)
                  showLabel: false
                  value: "auto"
                  options: [
                    { value: "auto", label: "Auto" },
                    { value: "toml", label: "TOML" },
                    { value: "kv", label: "Key=Val" },
                    { value: "space-kv", label: "Key Val" },
                    { value: "ini", label: "INI" },
                    { value: "hyprlua", label: "Hypr Lua" },
                    { value: "hyprconf", label: "Hypr Conf" },
                    { value: "tmux", label: "Tmux" },
                    { value: "jsonc", label: "JSONC" }
                  ]
                  foreground: root.fg
                  onPopupOpenChanged: root.openDropdowns = Math.max(0, root.openDropdowns + (popupOpen ? 1 : -1))
                  onChanged: function(v) { value = v }
                }
              }

              TextField {
                id: addReloadField
                width: parent.width
                placeholderText: strings.t("add.reloadPlaceholder")
                foreground: root.fg
                verticalPadding: Style.space(4)
                onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                Keys.onEscapePressed: { addReloadField.focus = false; root.addDrawerOpen = false }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(6)

                Item { Layout.fillWidth: true }

                Button {
                  text: Model.sanitizePlain(strings.t("action.cancel"), 40)
                  foreground: root.fg
                  bordered: true
                  onClicked: root.addDrawerOpen = false
                }
                Button {
                  text: Model.sanitizePlain(strings.t("add.submit"), 40)
                  foreground: root.fg
                  selected: true
                  bordered: true
                  enabled: !root.busy && addPathField.text.trim() !== ""
                  onClicked: {
                    root.addDotfile(addPathField.text, addNameField.text, addFmtDrop.value, addReloadField.text)
                    addPathField.text = ""
                    addNameField.text = ""
                    addReloadField.text = ""
                  }
                }
              }
            }
          }

          // Search apps filter
          TextField {
            id: listSearchField
            width: parent.width
            placeholderText: strings.t("search.configsPlaceholder")
            text: root.listQuery
            foreground: root.fg
            verticalPadding: Style.space(5)
            onTextEdited: {
              root.listQuery = text
              root.listCursor = 0
            }
            onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
            Keys.onEscapePressed: {
              if (text !== "") {
                text = ""
                root.listQuery = ""
              }
              listSearchField.focus = false
              keyCatcher.forceActiveFocus()
            }
            Keys.onReturnPressed: {
              listSearchField.focus = false
              root.activateListCursor()
            }
          }

          PanelSeparator { foreground: root.fg }

          // Categorized branded app list
          Flickable {
            id: listFlick
            width: parent.width
            height: Math.min(listCol.implicitHeight, Style.space(400))
            contentWidth: width
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            Column {
              id: listCol
              width: listFlick.width
              spacing: Style.space(4)

              Text {
                visible: root.filteredConfigs.length === 0 && !root.busy
                textFormat: Text.PlainText
                width: parent.width
                text: strings.t("config.listEmpty")
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignHCenter
                topPadding: Style.space(18)
                bottomPadding: Style.space(18)
              }

              Repeater {
                model: root.categorizedConfigRows

                Loader {
                  id: catLoader
                  required property var modelData
                  required property int index
                  width: listCol.width

                  sourceComponent: catLoader.modelData.rowKind === "category" ? catHeaderComp : appCardComp

                  Component {
                    id: catHeaderComp
                    PanelSectionHeader {
                      width: listCol.width
                      topPadding: catLoader.index > 0 ? Style.space(8) : Style.space(2)
                      bottomPadding: Style.space(2)
                      text: String(catLoader.modelData.categoryName || "")
                      foreground: root.fg
                    }
                  }

                  Component {
                    id: appCardComp
                    CursorSurface {
                      id: cfgRow
                      readonly property var cfg: catLoader.modelData.config
                      readonly property int flatIdx: Number(catLoader.modelData.configIndex || 0)
                      readonly property color accentBrand: root.brandColorFor(cfg)

                      width: listCol.width
                      implicitHeight: cfgRowLayout.implicitHeight + Style.space(12)
                      foreground: root.fg
                      accent: accentBrand
                      hasCursor: root.cursorActive && root.listCursor === flatIdx

                      MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                          root.cursorActive = true
                          root.listCursor = cfgRow.flatIdx
                        }
                        onClicked: root.openConfigById(cfgRow.cfg.id, false)
                      }

                      RowLayout {
                        id: cfgRowLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Style.space(7)
                        anchors.rightMargin: Style.space(6)
                        spacing: Style.space(10)

                        BrandIcon {
                          iconSource: String(cfgRow.cfg.iconSource || "")
                          iconGlyph: String(cfgRow.cfg.icon || "\u{F107B}")
                          brandColor: cfgRow.accentBrand
                          tileSize: Style.space(30)
                          dimmed: !cfgRow.cfg.exists
                        }

                        Column {
                          Layout.fillWidth: true
                          spacing: Style.space(1)

                          Row {
                            width: parent.width
                            spacing: Style.space(6)

                            Text {
                              textFormat: Text.PlainText
                              text: String(cfgRow.cfg.name || cfgRow.cfg.id)
                              color: root.fg
                              font.family: Style.font.family
                              font.pixelSize: Style.font.body
                              font.bold: true
                              elide: Text.ElideRight
                            }

                            Rectangle {
                              visible: Boolean(cfgRow.cfg.git && cfgRow.cfg.git.dirty)
                              width: Style.space(6)
                              height: Style.space(6)
                              radius: width / 2
                              color: root.urgentColor
                              anchors.verticalCenter: parent.verticalCenter
                            }
                          }

                          Text {
                            textFormat: Text.PlainText
                            width: parent.width
                            text: String(cfgRow.cfg.tagline || cfgRow.cfg.displayPath || "")
                            color: root.dimFg
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            elide: Text.ElideRight
                          }
                        }

                        // Subtle branded setting count or format pill
                        Rectangle {
                          implicitWidth: badgeText.implicitWidth + Style.space(10)
                          implicitHeight: badgeText.implicitHeight + Style.space(4)
                          radius: Style.cornerRadius
                          color: Qt.rgba(cfgRow.accentBrand.r, cfgRow.accentBrand.g, cfgRow.accentBrand.b, 0.14)
                          border.width: 1
                          border.color: Qt.rgba(cfgRow.accentBrand.r, cfgRow.accentBrand.g, cfgRow.accentBrand.b, 0.32)

                          Text {
                            id: badgeText
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: cfgRow.cfg.settingCount > 0
                              ? Commons.I18n.formatNumber(cfgRow.cfg.settingCount)
                              : Model.formatBadge(cfgRow.cfg.detectedFormat || cfgRow.cfg.format)
                            color: root.fg
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            font.bold: true
                          }
                        }

                        PanelActionButton {
                          iconText: "\u{F03CC}" // md-open_in_new
                          tooltipText: Model.sanitizePlain(strings.t("action.openRaw") + " (" + String(cfgRow.cfg.displayPath || "") + ")", 90)
                          foreground: root.fg
                          onClicked: root.openRawFile(cfgRow.cfg.path)
                        }

                        PanelActionButton {
                          iconText: "\u{F01B4}" // md-delete
                          tooltipText: Model.sanitizePlain(strings.t("action.remove"), 60)
                          foreground: root.dimFg
                          hoverColor: root.urgentColor
                          onClicked: root.removeDotfile(cfgRow.cfg.id, cfgRow.cfg.name)
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          PanelSeparator { foreground: root.fg }

          // Footer row
          RowLayout {
            width: parent.width
            spacing: Style.space(6)

            Button {
              iconText: "\u{F0169}" // md-code_braces
              text: Model.sanitizePlain(strings.t("action.editRegistry"), 40)
              foreground: root.fg
              bordered: true
              onClicked: root.openRegistryEditor()
            }

            Item { Layout.fillWidth: true }

            Button {
              iconText: "\u{F0674}" // md-auto_fix
              text: Model.sanitizePlain(strings.t("action.discover"), 40)
              foreground: root.fg
              bordered: true
              selected: root.discoverDrawerOpen
              onClicked: root.toggleDiscoverDrawer()
            }

            Button {
              iconText: "\u{F0415}" // md-plus
              text: Model.sanitizePlain(strings.t("action.add"), 40)
              foreground: root.fg
              bordered: true
              onClicked: {
                root.addDrawerOpen = !root.addDrawerOpen
                if (root.addDrawerOpen) root.discoverDrawerOpen = false
              }
            }
          }
        }

        // =================================================================
        // VIEW 2: BRANDED APP SETTINGS EDITOR
        // =================================================================
        Column {
          visible: root.viewMode === "config"
          width: parent.width
          spacing: Style.space(8)

          // Branded app header card
          Rectangle {
            width: parent.width
            implicitHeight: brandedHeaderRow.implicitHeight + Style.space(14)
            radius: Style.cornerRadius
            color: Qt.rgba(root.currentBrandColor.r, root.currentBrandColor.g, root.currentBrandColor.b, 0.10)
            border.width: 1
            border.color: Qt.rgba(root.currentBrandColor.r, root.currentBrandColor.g, root.currentBrandColor.b, 0.32)
            clip: true

            // Crisp left brand accent rail
            Rectangle {
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: Style.space(3)
              color: root.currentBrandColor
            }

            RowLayout {
              id: brandedHeaderRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(8)
              spacing: Style.space(8)

              PanelActionButton {
                iconText: Commons.I18n.rightToLeft ? "\u{F0054}" : "\u{F004D}" // md-arrow_left
                tooltipText: Model.sanitizePlain(strings.t("action.back"), 60)
                foreground: root.fg
                bordered: true
                onClicked: root.goBackToList()
              }

              BrandIcon {
                iconSource: String(root.currentConfig && root.currentConfig.iconSource || "")
                iconGlyph: String(root.currentConfig && root.currentConfig.icon || "\u{F107B}")
                brandColor: root.currentBrandColor
                tileSize: Style.space(32)
              }

              Column {
                Layout.fillWidth: true
                spacing: Style.space(1)

                Row {
                  width: parent.width
                  spacing: Style.space(6)
                  Text {
                    textFormat: Text.PlainText
                    text: String(root.currentConfig && root.currentConfig.name || "")
                    color: root.fg
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                    font.bold: true
                    elide: Text.ElideRight
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  text: String(root.currentConfig && root.currentConfig.displayPath || "")
                  color: root.dimFg
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideMiddle
                }
              }

              PanelActionButton {
                visible: Boolean(root.currentConfig && root.currentConfig.reload)
                iconText: "\u{F0450}" // md-refresh
                tooltipText: Model.sanitizePlain(strings.t("action.reload") + ": " + String(root.currentConfig && root.currentConfig.reload || ""), 90)
                foreground: root.fg
                enabled: !root.busy
                onClicked: root.reloadCurrentConfig()
              }

              PanelActionButton {
                iconText: "\u{F006F}" // md-backup_restore
                tooltipText: Model.sanitizePlain(strings.t("action.backups"), 60)
                foreground: root.currentBackups.length > 0 ? root.fg : root.dimFg
                bordered: root.backupsDrawerOpen
                onClicked: {
                  root.backupsDrawerOpen = !root.backupsDrawerOpen
                  if (root.backupsDrawerOpen) { root.gitDrawerOpen = false; root.addKeyDrawerOpen = false }
                }
              }

              PanelActionButton {
                iconText: "\u{F062C}" // md-source_branch
                tooltipText: Model.sanitizePlain(strings.t("action.git"), 60)
                foreground: (root.currentGit && root.currentGit.dirty) ? root.urgentColor : (root.currentGit && root.currentGit.tracked ? root.currentBrandColor : root.dimFg)
                bordered: root.gitDrawerOpen
                onClicked: {
                  root.gitDrawerOpen = !root.gitDrawerOpen
                  if (root.gitDrawerOpen) { root.backupsDrawerOpen = false; root.addKeyDrawerOpen = false }
                }
              }

              PanelActionButton {
                visible: root.agentAvailable && Boolean(root.currentConfig)
                iconText: "\u{F0674}" // md-auto_fix
                tooltipText: Model.sanitizePlain(strings.t("action.analyzeAgent"), 80)
                foreground: (root.currentConfig && !root.currentConfig.isPreset) ? root.currentBrandColor : root.dimFg
                enabled: !root.busy
                onClicked: if (root.currentConfig) root.launchAgentAnalyze(root.currentConfig.id, root.currentConfig.path, root.currentConfig.name)
              }

              PanelActionButton {
                iconText: "\u{F03CC}" // md-open_in_new
                tooltipText: Model.sanitizePlain(strings.t("action.openRaw"), 60)
                foreground: root.fg
                onClicked: if (root.currentConfig) root.openRawFile(root.currentConfig.path)
              }
            }
          }

          // Inline Backups & Restore drawer
          BorderSurface {
            visible: root.backupsDrawerOpen
            width: parent.width
            implicitHeight: backupsCol.implicitHeight + Style.space(14)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.fg, root.currentBrandColor)
            borderSpec: Border.controlSpec("normal", root.fg, root.currentBrandColor)

            Column {
              id: backupsCol
              anchors.fill: parent
              anchors.margins: Style.space(7)
              spacing: Style.space(6)

              RowLayout {
                width: parent.width
                PanelSectionHeader {
                  Layout.fillWidth: true
                  text: strings.tn("backups.title", root.currentBackups.length).arg(Commons.I18n.formatNumber(root.currentBackups.length))
                  foreground: root.fg
                }
                Button {
                  visible: root.currentBackups.length > 0
                  iconText: "\u{F054C}" // md-undo
                  text: Model.sanitizePlain(strings.t("action.revertLatest"), 40)
                  foreground: root.fg
                  bordered: true
                  enabled: !root.busy
                  onClicked: root.restoreBackup("")
                }
              }

              Text {
                visible: root.currentBackups.length === 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                text: strings.t("backups.empty")
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Repeater {
                model: root.currentBackups.slice(0, 6)

                RowLayout {
                  required property var modelData
                  width: backupsCol.width
                  spacing: Style.space(6)

                  Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: root.formatBackupTime(modelData.mtimeIso) + "  (" + Commons.I18n.formatNumber(modelData.size) + " B)"
                    color: root.fg
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                  }

                  Button {
                    text: Model.sanitizePlain(strings.t("action.restore"), 30)
                    foreground: root.fg
                    bordered: true
                    enabled: !root.busy
                    onClicked: root.restoreBackup(modelData.name)
                  }
                }
              }
            }
          }

          // Inline Git Status & Quick Commit drawer
          BorderSurface {
            visible: root.gitDrawerOpen
            width: parent.width
            implicitHeight: gitCol.implicitHeight + Style.space(14)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.fg, root.currentBrandColor)
            borderSpec: Border.controlSpec("normal", root.fg, root.currentBrandColor)

            Column {
              id: gitCol
              anchors.fill: parent
              anchors.margins: Style.space(7)
              spacing: Style.space(6)

              Text {
                visible: !(root.currentGit && root.currentGit.tracked)
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                text: strings.t("git.notTracked")
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Column {
                visible: Boolean(root.currentGit && root.currentGit.tracked)
                width: parent.width
                spacing: Style.space(6)

                PanelSectionHeader {
                  text: strings.t("git.branchMeta")
                    .arg(String(root.currentGit && root.currentGit.branch || "HEAD"))
                    .arg(String(root.currentGit && root.currentGit.displayRepoRoot || ""))
                  foreground: root.fg
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  text: {
                    var cnt = Number(root.currentGit && root.currentGit.changedCount || 0)
                    if (cnt <= 0) return strings.t("git.clean")
                    return strings.tn("git.changedFiles", cnt).arg(Commons.I18n.formatNumber(cnt))
                  }
                  color: (root.currentGit && root.currentGit.dirty) ? root.urgentColor : root.currentBrandColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: true
                }

                Repeater {
                  model: (root.currentGit && Array.isArray(root.currentGit.changedFiles)) ? root.currentGit.changedFiles.slice(0, 6) : []

                  Text {
                    required property var modelData
                    textFormat: Text.PlainText
                    width: gitCol.width
                    text: String(modelData.code || "M") + "  " + String(modelData.path || "")
                    color: root.dimFg
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideMiddle
                  }
                }

                TextField {
                  id: commitMsgField
                  visible: Boolean(root.currentGit && root.currentGit.dirty)
                  width: parent.width
                  placeholderText: strings.t("git.commitPlaceholder")
                  foreground: root.fg
                  verticalPadding: Style.space(4)
                  onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                  Keys.onEscapePressed: { commitMsgField.focus = false; root.gitDrawerOpen = false }
                }

                RowLayout {
                  visible: Boolean(root.currentGit && root.currentGit.dirty) && !root.commitAllArmed
                  width: parent.width
                  spacing: Style.space(6)

                  Item { Layout.fillWidth: true }

                  Button {
                    visible: Boolean(root.currentGit && root.currentGit.fileDirty)
                    iconText: "\u{F0718}" // md-source_commit
                    text: Model.sanitizePlain(strings.t("action.commitFile"), 40)
                    foreground: root.fg
                    selected: true
                    bordered: true
                    enabled: !root.busy
                    onClicked: {
                      var msg = commitMsgField.text.trim()
                      if (msg === "") msg = strings.t("git.defaultMessage").arg(String(root.currentConfig && root.currentConfig.name || "dotfile"))
                      root.commitCurrentGit(msg, "file")
                      commitMsgField.text = ""
                    }
                  }

                  Button {
                    iconText: "\u{F02A2}" // md-git
                    text: Model.sanitizePlain(strings.t("action.commitAll"), 40)
                    foreground: root.fg
                    bordered: true
                    enabled: !root.busy
                    onClicked: {
                      var msg = commitMsgField.text.trim()
                      if (msg === "") msg = strings.t("git.defaultMessage").arg(String(root.currentConfig && root.currentConfig.name || "dotfiles"))
                      root.commitAllMessage = msg
                      root.commitAllArmed = true
                    }
                  }
                }

                Column {
                  visible: Boolean(root.currentGit && root.currentGit.dirty) && root.commitAllArmed
                  width: parent.width
                  spacing: Style.space(6)

                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: strings.t("git.commitAllWarning")
                    color: root.urgentColor
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  RowLayout {
                    width: parent.width
                    spacing: Style.space(6)

                    Item { Layout.fillWidth: true }

                    Button {
                      text: Model.sanitizePlain(strings.t("action.cancel"), 40)
                      foreground: root.fg
                      bordered: true
                      onClicked: root.commitAllArmed = false
                    }
                    Button {
                      text: Model.sanitizePlain(strings.t("git.commitAllConfirm"), 40)
                      foreground: root.fg
                      selected: true
                      bordered: true
                      enabled: !root.busy
                      onClicked: {
                        root.commitCurrentGit(root.commitAllMessage, "all")
                        root.commitAllArmed = false
                        commitMsgField.text = ""
                      }
                    }
                  }
                }
              }
            }
          }

          // Search settings + Raw/Curated toggle + Add Key button row
          RowLayout {
            width: parent.width
            spacing: Style.space(6)

            TextField {
              id: settingsSearchField
              Layout.fillWidth: true
              placeholderText: strings.t("search.settingsPlaceholder")
              text: root.settingsQuery
              foreground: root.fg
              verticalPadding: Style.space(4)
              onTextEdited: root.settingsQuery = text
              onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
              Keys.onEscapePressed: {
                if (text !== "") {
                  text = ""
                  root.settingsQuery = ""
                }
                settingsSearchField.focus = false
                keyCatcher.forceActiveFocus()
              }
            }

            // Optional toggle to reveal raw non-curated keys in curated apps
            PanelActionButton {
              visible: Boolean(root.currentConfig && root.currentConfig.curatedOnly && (root.showAllRaw || Number(root.currentConfig.hiddenRawCount || 0) > 0))
              iconText: "\u{F0169}" // md-code_braces
              tooltipText: root.showAllRaw
                ? Model.sanitizePlain(strings.t("action.showCurated"), 80)
                : Model.sanitizePlain(strings.t("action.showAll").arg(Commons.I18n.formatNumber(Number(root.currentConfig && root.currentConfig.hiddenRawCount || 0))), 80)
              foreground: root.showAllRaw ? root.currentBrandColor : root.dimFg
              bordered: true
              enabled: !root.busy
              onClicked: root.toggleAllRaw()
            }

            PanelActionButton {
              iconText: "\u{F0415}" // md-plus
              tooltipText: Model.sanitizePlain(strings.t("action.addKey"), 60)
              foreground: root.fg
              bordered: true
              onClicked: {
                root.addKeyDrawerOpen = !root.addKeyDrawerOpen
                if (root.addKeyDrawerOpen) { root.backupsDrawerOpen = false; root.gitDrawerOpen = false }
              }
            }
          }

          // Inline Add Setting Key drawer
          BorderSurface {
            visible: root.addKeyDrawerOpen
            width: parent.width
            implicitHeight: addKeyCol.implicitHeight + Style.space(14)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.fg, root.currentBrandColor)
            borderSpec: Border.controlSpec("normal", root.fg, root.currentBrandColor)

            Column {
              id: addKeyCol
              anchors.fill: parent
              anchors.margins: Style.space(7)
              spacing: Style.space(6)

              PanelSectionHeader {
                text: strings.t("addKey.title")
                foreground: root.fg
              }

              TextField {
                id: newKeyField
                width: parent.width
                placeholderText: strings.t("addKey.keyPlaceholder")
                foreground: root.fg
                verticalPadding: Style.space(4)
                onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                Keys.onEscapePressed: { newKeyField.focus = false; root.addKeyDrawerOpen = false }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(6)

                TextField {
                  id: newValField
                  Layout.fillWidth: true
                  placeholderText: strings.t("addKey.valuePlaceholder")
                  foreground: root.fg
                  verticalPadding: Style.space(4)
                  onActiveFocusChanged: root.focusedInputs = Math.max(0, root.focusedInputs + (activeFocus ? 1 : -1))
                  Keys.onEscapePressed: { newValField.focus = false; root.addKeyDrawerOpen = false }
                }

                Dropdown {
                  id: newTypeDrop
                  Layout.preferredWidth: Style.space(96)
                  showLabel: false
                  value: "string"
                  options: [
                    { value: "string", label: "Text" },
                    { value: "bool", label: "Bool" },
                    { value: "int", label: "Int" },
                    { value: "float", label: "Float" }
                  ]
                  foreground: root.fg
                  onPopupOpenChanged: root.openDropdowns = Math.max(0, root.openDropdowns + (popupOpen ? 1 : -1))
                  onChanged: function(v) { value = v }
                }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(6)
                Item { Layout.fillWidth: true }
                Button {
                  text: Model.sanitizePlain(strings.t("action.cancel"), 30)
                  foreground: root.fg
                  bordered: true
                  onClicked: root.addKeyDrawerOpen = false
                }
                Button {
                  text: Model.sanitizePlain(strings.t("addKey.submit"), 40)
                  foreground: root.fg
                  selected: true
                  bordered: true
                  enabled: !root.busy && newKeyField.text.trim() !== ""
                  onClicked: {
                    root.saveSetting(newKeyField.text.trim(), newValField.text, newTypeDrop.value, 0)
                    newKeyField.text = ""
                    newValField.text = ""
                  }
                }
              }
            }
          }

          PanelSeparator { foreground: root.fg }

          // Missing file warning banner
          Text {
            visible: Boolean(root.currentConfig && !root.currentConfig.exists)
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.Wrap
            text: strings.t("config.missing")
            color: root.urgentColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          // Scrollable sectioned settings list
          Flickable {
            id: settingsFlick
            width: parent.width
            height: Math.min(Math.max(settingsCol.implicitHeight, Style.space(80)), Style.space(410))
            contentWidth: width
            contentHeight: settingsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            Column {
              id: settingsCol
              width: settingsFlick.width
              spacing: Style.space(5)

              Text {
                visible: root.flatSettingRows.length === 0 && !root.busy
                textFormat: Text.PlainText
                width: parent.width
                text: strings.t("config.empty")
                color: root.dimFg
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignHCenter
                topPadding: Style.space(20)
                bottomPadding: Style.space(20)
              }

              Repeater {
                model: root.flatSettingRows

                Loader {
                  id: rowLoader
                  required property var modelData
                  required property int index
                  width: settingsCol.width

                  sourceComponent: rowLoader.modelData.rowKind === "section" ? sectionHeaderComp : settingRowComp

                  Component {
                    id: sectionHeaderComp
                    Column {
                      width: settingsCol.width
                      spacing: Style.space(3)
                      topPadding: rowLoader.index > 0 ? Style.space(6) : 0

                      PanelSectionHeader {
                        text: String(rowLoader.modelData.sectionName || "General")
                        foreground: root.fg
                      }
                      PanelSeparator {
                        foreground: root.fg
                        strength: 0.08
                      }
                    }
                  }

                  Component {
                    id: settingRowComp
                    SettingRow {
                      width: settingsCol.width
                      bar: root.bar
                      brandAccent: root.currentBrandColor
                      itemData: rowLoader.modelData.item
                      busy: root.busy
                      saveLabel: strings.t("action.save")
                      notSetLabel: strings.t("config.notSetInFile")
                      notWrittenLabel: strings.t("config.notWritten")
                      onValueCommitted: function(k, v, t, occ) {
                        root.saveSetting(k, v, t, occ)
                      }
                      onEditingFocusChanged: function(active) {
                        root.focusedInputs = Math.max(0, root.focusedInputs + (active ? 1 : -1))
                      }
                      onDropdownStateChanged: function(isOpen) {
                        root.openDropdowns = Math.max(0, root.openDropdowns + (isOpen ? 1 : -1))
                      }
                    }
                  }
                }
              }
            }
          }
        }

        // =================================================================
        // SHARED STATUS TOAST
        // =================================================================
        BorderSurface {
          id: toastBanner
          visible: opacity > 0.01
          opacity: root.toastVisible ? 1.0 : 0.0
          width: parent.width
          implicitHeight: root.toastVisible ? (toastLabel.implicitHeight + Style.space(10)) : 0
          radius: Style.cornerRadius
          color: root.toastIsError
            ? Qt.rgba(root.urgentColor.r, root.urgentColor.g, root.urgentColor.b, 0.18)
            : Qt.rgba(root.currentBrandColor.r, root.currentBrandColor.g, root.currentBrandColor.b, 0.16)
          borderSpec: Border.controlSpec(root.toastIsError ? "focus" : "selected", root.toastIsError ? root.urgentColor : root.fg, root.currentBrandColor)

          Behavior on opacity {
            NumberAnimation {
              duration: Style.duration(root.toastVisible ? 160 : 120)
              easing.type: Easing.OutCubic
            }
          }

          Text {
            id: toastLabel
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            text: root.toastText
            color: root.toastIsError ? root.urgentColor : root.fg
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
