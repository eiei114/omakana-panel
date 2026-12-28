import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "eiei114.omakana"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string repository: "https://github.com/eiei114/omakana"
  readonly property int reviewRows: 5

  property bool popupOpen: false
  property bool loaded: false
  property bool installed: false
  property var info: ({ version: "", running: false, enabled: false, active: false, history: false, entries: 0 })
  property var rows: []
  property string latest: ""
  property string updateState: "" // "", checking, current, available, failed
  property bool failed: false

  // シェルが見ている fcitx5 の状態。バーの言語表示と同じもの。
  readonly property var live: InputMethodState.state || ({})
  readonly property bool active: installed && (live.current !== undefined ? live.current === "omakana" : info.active)
  readonly property bool ready: installed && info.running && info.enabled

  function close() { popupOpen = false }

  function refresh() {
    if (!statusProc.running) statusProc.running = true
    if (!reportProc.running) reportProc.running = true
  }

  function act(command) {
    if (actionProc.running) return
    root.failed = false
    actionProc.command = command
    actionProc.running = true
  }

  function checkUpdate() {
    if (updateProc.running) return
    root.updateState = "checking"
    updateProc.running = true
  }

  function openPage(path) {
    root.close()
    openProc.command = ["xdg-open", root.repository + path]
    openProc.running = true
  }

  // 切り替えは、入力していたアプリに焦点が戻ってから行う。
  function switchInput() {
    var methods = root.live.methods || []
    var direct = "keyboard-us"
    for (var i = 0; i < methods.length; i++)
      if (/^keyboard-[A-Za-z0-9_-]+$/.test(methods[i])) { direct = methods[i]; break }
    switchTimer.target = root.active ? direct : "omakana"
    root.close()
    switchTimer.restart()
  }

  onPopupOpenChanged: if (popupOpen) refresh()
  Component.onCompleted: refresh()

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Timer {
    id: switchTimer
    property string target: "omakana"
    interval: 200
    onTriggered: {
      switchProc.command = ["fcitx5-remote", "-s", target]
      switchProc.running = true
    }
  }

  // 設定で頼まれたときだけ、起動の少し後と1日ごとに確かめる。
  Timer {
    running: root.installed && root.setting("checkUpdates", false) === true
    interval: root.updateState === "" ? 60000 : 86400000
    repeat: true
    onTriggered: root.checkUpdate()
  }

  Process {
    id: statusProc
    // コマンドがなくても onExited が来るように、シェルから呼ぶ。
    command: ["sh", "-c", "command -v omakana >/dev/null || exit 127; exec omakana status --json"]
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    onExited: function(code) {
      var value = code === 0 ? Model.status(statusOut.text) : null
      root.installed = value !== null
      if (value) root.info = value
      root.loaded = true
    }
  }

  Process {
    id: reportProc
    command: ["sh", "-c", "command -v omakana >/dev/null || exit 127; exec omakana history report --json --days 7 --limit 200"]
    stdout: StdioCollector { id: reportOut; waitForEnd: true }
    onExited: function(code) { root.rows = code === 0 ? Model.review(reportOut.text, root.reviewRows) : [] }
  }

  Process {
    id: actionProc
    onExited: function(code) {
      root.failed = code !== 0
      root.refresh()
    }
  }

  Process { id: switchProc }
  Process { id: openProc }

  Process {
    id: updateProc
    command: ["curl", "-fsS", "--proto", "=https", "--max-time", "10", "--max-filesize", "262144",
      "-H", "Accept: application/vnd.github+json", "https://api.github.com/repos/eiei114/omakana/releases/latest"]
    stdout: StdioCollector { id: updateOut; waitForEnd: true }
    onExited: function(code) {
      var release = code === 0 ? Model.parse(updateOut.text) : null
      root.latest = release ? Model.version(release.tag_name) : ""
      root.updateState = !root.latest ? "failed"
        : Model.newer(root.latest, root.info.version || "0.1.0") ? "available" : "current"
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󱌴"
    dimmed: !root.active
    tooltipText: !root.loaded ? "Omakana"
      : !root.installed ? strings.t("tooltip.missing")
      : root.active ? strings.t("tooltip.on") : strings.t("tooltip.off")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.MiddleButton && root.ready) root.switchInput()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentHeight: content.implicitHeight
      clip: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds

      Card {
        id: content
        width: parent.width
        widget: root
        texts: strings
      }
    }
  }
}
