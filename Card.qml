import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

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

  // ---- 本体が入っていない

  Label {
    visible: root.widget.loaded && !root.widget.installed
    text: root.texts.t("missing.text")
  }
  Button {
    visible: root.widget.loaded && !root.widget.installed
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
