#!/bin/bash
# README の画像 (preview.png と preview.ja.png) を、見本の内容で描き直す。画面、設定、入力履歴には触れない。
#   scripts/preview.sh 0.3.0      表示する Omakana の版
# 要るもの: Omarchy、ImageMagick
set -euo pipefail

if (($# != 1)); then
  sed -n '2,4s/^# *//p' "$0" >&2
  exit 2
fi
version=$1
plugin=$(realpath "$(dirname "$0")/..")
export OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# 色は Tokyo Night にそろえる。
theme=$work/home/.local/state/omarchy/current
mkdir -p "$theme" "$work/run" "$work/config"
chmod 700 "$work/run"
cp -r "$OMARCHY_PATH/themes/tokyo-night" "$theme/next-theme"
HOME=$work/home "$OMARCHY_PATH/bin/omarchy-theme-set-templates"
mv "$theme/next-theme" "$theme/theme"

for item in "$OMARCHY_PATH"/shell/*; do
  [[ ${item##*/} == shell.qml ]] || ln -s "$item" "$work/config/"
done
mkdir "$work/config/plugin"
cp -r "$plugin/Card.qml" "$plugin/Model.js" "$plugin/i18n" "$work/config/plugin/"
cat > "$work/config/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "plugin"

ShellRoot {
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("plugin/i18n") }

  // BarWidget.qml の代わりに、見本の状態を渡す。
  QtObject {
    id: sample
    property bool loaded: true
    property bool installed: true
    property bool ready: true
    property bool active: true
    property bool failed: false
    property bool unanswered: false
    property bool optimizing: false
    property int addedRows: 4
    property bool noAgentList: false
    property string latest: ""
    property string updateState: "current"
    property var info: ({ version: Quickshell.env("PREVIEW_VERSION"), running: true, enabled: true, active: true, history: true, entries: 248,
      optimize: { auto: 300, agent: "Claude Code", supported: true, running: false, pending: 248, corrected: 12, result: "ok", reason: "", error: "", count: 2,
        added: [{ reading: "おまーきー", text: "Omarchy" }, { reading: "はいぱーらんど", text: "Hyprland" }] } })
    property var rows: [
      { typed: "kisyade", text: "汽車で" },
      { typed: "junni", text: "" },
      { typed: "hasiwowataru", text: "端を渡る" },
      { typed: "sutajio", text: "studio" }
    ]
  }

  FloatingWindow {
    implicitWidth: frame.width
    implicitHeight: frame.height

    Rectangle {
      id: frame
      width: card.width + 28
      height: card.implicitHeight + 28
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: 2

      Card { id: card; x: 14; y: 14; width: 340; widget: sample; texts: strings }
    }
  }

  Timer {
    interval: 1500
    running: true
    onTriggered: frame.grabToImage(function(result) {
      result.saveToFile(Quickshell.env("PREVIEW_OUT"))
      Qt.quit()
    }, Qt.size(frame.width * 3, frame.height * 3))
  }
}
QML

for language in en ja; do
  echo "$language" > "$work/language"
  env -u DISPLAY -u WAYLAND_DISPLAY HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_STATE_HOME="$work/home/.local/state" \
    XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/run" OMARCHY_LANGUAGE_FILE="$work/language" \
    PREVIEW_VERSION="$version" PREVIEW_OUT="$work/$language.png" \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
    timeout 20 quickshell -p "$work/config" --no-color > "$work/$language.log" 2>&1 || true
  if [[ ! -s $work/$language.png ]] || grep -F "$work/config/plugin" "$work/$language.log" >&2; then
    cat "$work/$language.log" >&2
    exit 1
  fi
done
magick "$work/en.png" -strip "$plugin/preview.png"
magick "$work/ja.png" -strip "$plugin/preview.ja.png"
echo "preview.png, preview.ja.png: Omakana $version"
