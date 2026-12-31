import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Column {
  id: root

  required property var widget
  required property var texts
  readonly property color foreground: Commons.Color.popups.text
  readonly property color faint: Qt.darker(foreground, 1.5)

  spacing: Style.space(10)

  component Label: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    wrapMode: Text.WordWrap
    width: parent ? parent.width : 0
  }

  Item {
    width: parent.width
    height: Math.max(title.implicitHeight, version.implicitHeight)

    Label {
      id: title
      anchors.left: parent.left
      width: implicitWidth
      text: "Omakana"
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    Label {
      id: version
      anchors.right: parent.right
      anchors.baseline: title.baseline
      width: implicitWidth
      text: root.widget.info.version
      color: root.faint
      font.pixelSize: Style.font.caption
      visible: root.widget.installed && text !== ""
    }
  }

  // ---- 本体が答えない

  Label {
    visible: root.widget.unanswered
    text: root.texts.t("unanswered.text")
    color: Commons.Color.urgent
    font.pixelSize: Style.font.caption
  }

  // ---- 本体が入っていない

  Label {
    visible: root.widget.loaded && !root.widget.installed && !root.widget.unanswered
    text: root.texts.t("missing.text")
  }
  Button {
    visible: root.widget.loaded && !root.widget.installed && !root.widget.unanswered
    text: root.texts.t("missing.button")
    iconText: "󰏌"
    bordered: true
    foreground: root.foreground
    onClicked: root.widget.openPage("#readme")
  }

  // ---- 入力方式に入っていない

  Label {
    visible: root.widget.installed && !root.widget.info.running
    text: root.texts.t("stopped.text")
  }
  Label {
    visible: root.widget.installed && root.widget.info.running && !root.widget.info.enabled
    text: root.texts.t("disabled.text")
  }
  Button {
    visible: root.widget.installed && root.widget.info.running && !root.widget.info.enabled
    text: root.texts.t("disabled.button")
    bordered: true
    foreground: root.foreground
    onClicked: root.widget.act(["omakana", "enable"])
  }

  // ---- 切り替え

  Toggle {
    visible: root.widget.ready
    width: parent.width
    foreground: root.foreground
    label: root.texts.t("input.label")
    description: root.texts.t("input.description")
    checked: root.widget.active
    onClicked: root.widget.switchInput()
  }

  Toggle {
    visible: root.widget.installed
    width: parent.width
    foreground: root.foreground
    label: root.texts.t("history.label")
    description: root.widget.info.history
      ? root.texts.tn("history.on", root.widget.info.entries).arg(Commons.I18n.formatNumber(root.widget.info.entries))
      : root.texts.t("history.off")
    checked: root.widget.info.history
    onClicked: root.widget.act(["omakana", "history", root.widget.info.history ? "off" : "on"])
  }

  // ---- 見返す

  PanelSectionHeader {
    visible: root.widget.rows.length > 0
    foreground: root.foreground
    text: root.texts.t("review.title")
  }

  Column {
    visible: root.widget.rows.length > 0
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: root.widget.rows

      Item {
        required property var modelData
        width: parent.width
        height: typed.implicitHeight

        Label {
          id: typed
          anchors.left: parent.left
          width: Math.round(parent.width * 0.5) - Style.space(6)
          text: modelData.typed
          color: root.faint
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
        }
        Label {
          anchors.right: parent.right
          width: Math.round(parent.width * 0.5)
          text: modelData.text !== "" ? modelData.text : root.texts.t("review.cancelled")
          color: modelData.text !== "" ? root.foreground : root.faint
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
        }
      }
    }
  }

  // ---- 最適化

  Column {
    id: optimize
    readonly property var state: root.widget.info.optimize || Model.optimize({})
    readonly property bool usable: state.supported && root.widget.info.history
    readonly property int remaining: Math.max(0, state.auto - state.pending)

    visible: root.widget.installed && !!root.widget.info.optimize
    width: parent.width
    spacing: Style.space(8)

    PanelSectionHeader {
      foreground: root.foreground
      text: root.texts.t("optimize.title")
    }

    Label {
      color: root.faint
      font.pixelSize: Style.font.caption
      text: !optimize.state.supported ? (optimize.state.agent !== "" ? root.texts.t("optimize.unsupported").arg(optimize.state.agent) : root.texts.t("optimize.noAgent"))
        : !root.widget.info.history ? root.texts.t("optimize.needsHistory")
        : root.texts.t("optimize.description").arg(optimize.state.agent)
    }
    Button {
      visible: !optimize.state.supported
      bordered: true
      foreground: root.foreground
      fontSize: Style.font.caption
      text: root.texts.t("optimize.choose")
      onClicked: root.widget.chooseAgent()
    }
    Label {
      visible: !optimize.state.supported && root.widget.noAgentList
      font.pixelSize: Style.font.caption
      text: root.texts.t("optimize.chooseByHand")
    }

    Item {
      visible: optimize.usable || optimize.state.auto > 0
      width: parent.width
      height: choices.implicitHeight

      Label {
        anchors.left: parent.left
        anchors.right: choices.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        text: root.texts.t("optimize.auto")
      }
      ButtonGroup {
        id: choices
        anchors.right: parent.right
        foreground: root.foreground
        fontSize: Style.font.caption
        options: Model.thresholds(optimize.state.auto).map(function(n) {
          return { value: String(n), label: n === 0 ? root.texts.t("optimize.off") : root.texts.t("optimize.every").arg(Commons.I18n.formatNumber(n)) }
        })
        value: String(optimize.state.auto)
        onChanged: function(value) { root.widget.act(["omakana", "optimize", "--auto", value === "0" ? "off" : value]) }
      }
    }

    Item {
      visible: optimize.usable
      width: parent.width
      height: Math.max(run.implicitHeight, waiting.implicitHeight)

      Column {
        id: waiting
        anchors.left: parent.left
        anchors.right: run.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Label {
          text: root.widget.optimizing ? root.texts.t("optimize.asking").arg(optimize.state.agent)
            : optimize.state.corrected > 0 ? root.texts.tn("optimize.corrected", optimize.state.corrected).arg(Commons.I18n.formatNumber(optimize.state.corrected))
            : root.texts.t("optimize.noCorrected")
        }
        Label {
          visible: text !== ""
          color: root.faint
          font.pixelSize: Style.font.caption
          text: root.widget.optimizing ? root.texts.t("optimize.wait")
            : optimize.state.auto === 0 || optimize.state.result === "failed" ? ""
            : optimize.remaining > 0 ? root.texts.tn("optimize.left", optimize.remaining).arg(Commons.I18n.formatNumber(optimize.remaining))
            : root.texts.t("optimize.soon")
        }
      }
      Button {
        id: run
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        bordered: true
        enabled: !root.widget.optimizing && optimize.state.corrected > 0
        opacity: enabled ? 1 : 0.5
        foreground: root.foreground
        fontSize: Style.font.caption
        text: root.widget.optimizing ? root.texts.t("optimize.running") : root.texts.t("optimize.run")
        onClicked: root.widget.optimize()
      }
    }

    Label {
      visible: text !== "" && optimize.usable && !root.widget.optimizing
      color: optimize.state.result === "failed" ? Commons.Color.urgent : root.faint
      font.pixelSize: Style.font.caption
      text: optimize.state.result === "failed"
        ? (optimize.state.reason === "timeout" ? root.texts.t("optimize.failed.timeout").arg(optimize.state.agent)
            : optimize.state.reason === "unreadable" ? root.texts.t("optimize.failed.unreadable").arg(optimize.state.agent)
            : optimize.state.reason === "missing" ? root.texts.t("optimize.failed.missing").arg(optimize.state.agent)
            : root.texts.t("optimize.failed").arg(optimize.state.agent).arg(optimize.state.error))
          + (optimize.state.auto > 0 ? root.texts.t("optimize.retry") : "")
        : optimize.state.result === "ok" && optimize.state.count === 0 ? root.texts.t("optimize.nothing") : ""
    }

    // 最後に加えた語。1つずつでも、まとめてでも外せる。
    Item {
      visible: optimize.state.added.length > 0
      width: parent.width
      height: undo.implicitHeight

      Label {
        anchors.left: parent.left
        anchors.right: undo.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        text: root.texts.tn("optimize.added", optimize.state.added.length).arg(Commons.I18n.formatNumber(optimize.state.added.length))
      }
      Button {
        id: undo
        anchors.right: parent.right
        bordered: true
        enabled: !root.widget.optimizing
        opacity: enabled ? 1 : 0.5
        foreground: root.foreground
        fontSize: Style.font.caption
        text: root.texts.t("optimize.undo")
        onClicked: root.widget.act(["omakana", "optimize", "--undo"])
      }
    }

    Column {
      visible: optimize.state.added.length > 0
      width: parent.width

      Repeater {
        model: optimize.state.added.slice(0, root.widget.addedRows)

        Item {
          id: word
          required property var modelData
          width: parent.width
          height: remove.implicitHeight

          Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(parent.width * 0.5) - Style.space(6)
            text: word.modelData.reading
            color: root.faint
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
          }
          Label {
            anchors.left: parent.left
            anchors.leftMargin: Math.round(parent.width * 0.5)
            anchors.right: remove.left
            anchors.rightMargin: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
            text: word.modelData.text
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
          }
          PanelActionButton {
            id: remove
            anchors.right: parent.right
            iconText: "󰅖"
            fontSize: Style.font.body
            foreground: root.faint
            hoverColor: root.foreground
            enabled: !root.widget.optimizing
            tooltipText: root.texts.t("optimize.remove")
            onClicked: root.widget.act(["omakana", "words", "remove", word.modelData.reading, word.modelData.text])
          }
        }
      }
      Label {
        readonly property int more: optimize.state.added.length - root.widget.addedRows
        visible: more > 0
        topPadding: Style.space(4)
        color: root.faint
        font.pixelSize: Style.font.caption
        text: root.texts.tn("optimize.more", Math.max(1, more)).arg(Commons.I18n.formatNumber(more))
      }
    }
  }

  // ---- 新しい版

  Item {
    visible: root.widget.installed
    width: parent.width
    height: update.implicitHeight

    Label {
      anchors.left: parent.left
      anchors.right: update.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      color: root.widget.updateState === "available" ? root.foreground : root.faint
      font.pixelSize: Style.font.caption
      text: root.widget.updateState === "available" ? root.texts.t("update.available").arg(root.widget.latest)
        : root.widget.updateState === "current" ? root.texts.t("update.current")
        : root.widget.updateState === "failed" ? root.texts.t("update.failed")
        : root.texts.t("update.idle")
    }
    Button {
      id: update
      anchors.right: parent.right
      bordered: true
      foreground: root.foreground
      fontSize: Style.font.caption
      text: root.widget.updateState === "available" ? root.texts.t("update.open")
        : root.widget.updateState === "checking" ? root.texts.t("update.checking") : root.texts.t("update.check")
      onClicked: root.widget.updateState === "available" ? root.widget.openPage("/releases/latest") : root.widget.checkUpdate()
    }
  }

  Label {
    visible: root.widget.failed
    text: root.texts.t("error.action")
    color: Commons.Color.urgent
    font.pixelSize: Style.font.caption
  }
}
