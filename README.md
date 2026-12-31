<img src="preview.png" alt="Omakana panel" width="420">

# Omakana panel

A bar widget for [Omakana](https://github.com/eiei114/omakana), a Japanese input method for Omarchy.
This is an unofficial community project.

- See whether Omakana is on, and switch it
- Turn its input history on and off, and see how much it holds
- Look back at input from the last 7 days that you had to correct
- Let your default Omarchy agent add the words Omakana is missing, now or after every 100, 300 or 1000 new entries
- Check for a new version of Omakana

**日本語:** [Omakana](https://github.com/eiei114/omakana) を上部バーから操作するパネルです。オン・オフ、入力履歴、
うまく変換できなかった入力の見返し、
エージェントによる最適化、新しい版の確認ができます。Omarchy の言語が日本語なら、表示も日本語になります。

## Requirements

- Omarchy 4.5 or later
- [Omakana](https://github.com/eiei114/omakana#入れる) itself. Without it the panel only shows a link
  to its instructions. The review list and the version number need Omakana 0.1.1 or later, and the
  Optimize section 0.3.0 or later.
- `curl` for the update check, `xdg-open` for links, and `bash` and `timeout` to run commands; Omarchy has them all

## Install

[Omakana's one-line installer](https://github.com/eiei114/omakana#入れる) adds this panel for you on Omarchy. To add only the panel:

```bash
omarchy plugin add https://github.com/eiei114/omakana-panel --enable
```

Left click opens the panel. Middle click switches Omakana on and off.

## Remove

```bash
omarchy plugin remove eiei114.omakana
```

This leaves Omakana and its history alone.

## What it runs and reads

- `omakana status` and `omakana history report` when the shell starts and when you open the panel. These read the input
  history in `~/.local/state/omakana/`, if you turned it on. It is shown in the panel.
- `omakana enable`, `omakana history on|off` and `fcitx5-remote -s` when you press the matching control.
- `omakana optimize` when you press **Run now**, and `omakana optimize --auto`, `omakana optimize --undo` or
  `omakana words remove` when you press the matching control.
  Optimizing shows your default agent the input you corrected; if its model runs elsewhere, that input is sent there.
  `omakana optimize --show` prints exactly what it would get.
- `omakana optimize --if-due` every 10 minutes. It does nothing unless you chose a number of entries under **Automatic**, and
  that is off by default.
- One desktop notification when optimizing ends while the panel is closed. An automatic run only sends it if it added words.
- `omarchy-shell omarchy.agents open` when you press **Choose an agent**.
- One request to `api.github.com` when you press **Check for updates**. To let it check by itself, one minute after the
  shell starts and then once a day, turn this on:

  ```bash
  omarchy bar set eiei114.omakana checkUpdates true --json
  ```

  It is off by default. The panel never downloads or installs an update; it opens the release page.

Every command it waits for has a deadline and a cap on the output it keeps, applied before the output reaches the shell:
10 seconds and 64 KiB for the status, 15 seconds and 512 KiB for the history report, 15 seconds and 256 KiB for the update
check, and 330 seconds for optimizing, just past the 300 that Omakana itself gives your agent. The rest get 5 to 15 seconds
and none of their output is kept. A command that ignores its deadline is killed 5 seconds later.

## Develop

```bash
node --test tests/
omarchy plugin validate .
omarchy agent look plugin .
```

`scripts/preview.sh 0.3.0` redraws `preview.png` and `preview.ja.png` with sample data. The number is the Omakana version to show.

## License

[MIT](LICENSE)
