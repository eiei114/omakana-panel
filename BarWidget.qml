import QtQuick
import Quickshell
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
  readonly property int addedRows: 4

  property bool popupOpen: false
  property bool loaded: false
  property bool installed: false
  property var info: ({ version: "", running: false, enabled: false, active: false, history: false, entries: 0, optimize: null })
  property var rows: []
  property string latest: ""
  property string updateState: "" // "", checking, current, available, failed
  property bool failed: false
  property bool unanswered: false // omakana はあるのに、status が読めなかった
  property bool noAgentList: false
  property bool stale: false     // status を読んでいる間に、また変わった
  property string announce: ""   // 終わった最適化を知らせる: "", manual, auto

  // シェルが見ている fcitx5 の状態。バーの言語表示と同じもの。
  readonly property var live: InputMethodState.state || ({})
  readonly property bool active: installed && (live.current !== undefined ? live.current === "omakana" : info.active)
  readonly property bool ready: installed && info.running && info.enabled
  readonly property bool optimizing: optimizeProc.running || (info.optimize !== null && info.optimize.running)

  function close() { popupOpen = false }

  function refresh() {
    if (statusProc.running) root.stale = true
    else statusProc.running = true
    if (!reportProc.running) reportProc.running = true
  }

  function act(command) {
    if (actionProc.running) return
    root.failed = false
    actionProc.command = Model.bounded(15, 0, command)
    actionProc.running = true
  }

  function optimize(automatic) {
    if (optimizeProc.running) return
    if (automatic !== true) root.failed = false
    optimizeProc.automatic = automatic === true
    // omakana は答えを300秒まで待ち、だめなら理由を残して終わる。期限はその後に来るようにする。
    // 使うのは、何か書いたかどうかだけ。
    optimizeProc.command = Model.bounded(330, 16, automatic === true ? ["omakana", "optimize", "--if-due"] : ["omakana", "optimize"])
    optimizeProc.running = true
  }

  function chooseAgent() {
    root.close()
    agentsProc.running = true
  }

  // パネルを閉じている間に終わったら知らせる。自動のときは、辞書が変わったときだけ。
  function notify() {
    var kind = root.announce
    var state = root.info.optimize
    root.announce = ""
    if (kind === "" || root.popupOpen || !state) return
    var added = state.result === "ok" ? state.count : 0
    if (kind === "auto" && added === 0) return
    var words = state.added.map(function(word) { return Model.plainBody(word.text) })
    noticeProc.command = Model.bounded(10, 0, ["omarchy-notification-send", "--app-name", "Omakana", "-g", "󱌴",
      added > 0 ? strings.tn("notice.added", added).arg(Commons.I18n.formatNumber(added))
        : state.result === "failed" ? strings.t("notice.failed") : strings.t("notice.nothing"),
      added > 0 ? strings.t("notice.words").arg(words.slice(0, 5).join(strings.t("notice.separator")) + (words.length > 5 ? "…" : ""))
        : state.result === "failed" ? strings.t("notice.open") : ""])
    noticeProc.running = true
  }

  function checkUpdate() {
    if (updateProc.running) return
    root.updateState = "checking"
    updateProc.running = true
  }

  function openPage(path) {
    root.close()
    // ブラウザーがそのまま動き続けることがあるので、待たずに切り離す。
    Quickshell.execDetached(["xdg-open", root.repository + path])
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
      switchProc.command = Model.bounded(5, 0, ["fcitx5-remote", "-s", target])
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

  // 自動で行うか、件数がたまったかは omakana が決める。モニターごとにバーがあっても、動くのは1つだけ。
  Timer {
    running: root.installed && root.info.optimize !== null
    interval: 600000
    repeat: true
    onTriggered: root.optimize(true)
  }

  // ほかで動いている最適化が終わるのを待つ。
  Timer {
    running: root.popupOpen && root.info.optimize !== null && root.info.optimize.running && !optimizeProc.running
    interval: 3000
    repeat: true
    onTriggered: root.refresh()
  }

  Process {
    id: statusProc
    command: Model.bounded(10, 65536, ["omakana", "status", "--json"])
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    onExited: function(code) {
      var value = code === 0 ? Model.status(statusOut.text) : null
      // 読めなかっただけなら、前の状態を残す。
      if (value) root.info = value
      if (value || code === 127) root.installed = value !== null
      root.unanswered = !value && code !== 127
      root.loaded = true
      if (root.stale) {
        root.stale = false
        Qt.callLater(root.refresh)
      } else if (value) {
        root.notify()
      } else {
        root.announce = ""
      }
    }
  }

  Process {
    id: reportProc
    command: Model.bounded(15, 524288, ["omakana", "history", "report", "--json", "--days", "7", "--limit", "200"])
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

  // うまくいかなかった理由は、次の status に入る。
  Process {
    id: optimizeProc
    property bool automatic: false
    // まだ行わないときと、ほかのモニターのバーが行っているときは、何も書かない。
    stdout: StdioCollector { id: optimizeOut; waitForEnd: true }
    onExited: function(code) {
      // 自分で終わったときは 0 か 1。止められたときは、前回の結果しか残っていないので知らせない。
      if (code !== 0 && code !== 1) root.failed = root.failed || !automatic
      else if (optimizeOut.text !== "") root.announce = automatic ? "auto" : "manual"
      if (optimizeOut.text !== "" || !automatic) root.refresh()
    }
  }

  Process { id: noticeProc }

  // エージェントの一覧は、バーに置いていなければ開けない。そのときは端末での選び方を出す。
  Process {
    id: agentsProc
    command: Model.bounded(10, 0, ["omarchy-shell", "omarchy.agents", "open"])
    onExited: function(code) {
      root.noAgentList = code !== 0
      if (code !== 0) root.popupOpen = true
    }
  }

  Process { id: switchProc }

  Process {
    id: updateProc
    command: Model.bounded(15, 262144, ["curl", "-fsS", "--proto", "=https", "--max-time", "10", "--max-filesize", "262144",
      "-H", "Accept: application/vnd.github+json", "https://api.github.com/repos/eiei114/omakana/releases/latest"])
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
    tooltipText: !root.loaded || (root.unanswered && !root.installed) ? "Omakana"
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
