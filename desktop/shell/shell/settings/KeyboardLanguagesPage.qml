import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Keyboard › Keyboard Languages. The four languages the
// on-screen keyboard types: the one in use is ticked; a tap types in another;
// one that needs its input method (Chinese, Tamil) downloads it first, which
// asks for the password (atomos-keyboard-language says how).
Item {
  id: page

  property var settings: null
  // Shown only once the languages are read (SettingsWindow.pageReady).
  property bool ready: false

  width: parent ? parent.width : 0
  height: column.height

  property var languages: []
  // The language being downloaded or switched to, and what it is doing.
  property string busy: ""
  property string busyWhat: ""
  property string failed: ""

  function load() {
    lister.collected = ""
    lister.running = true
  }
  Component.onCompleted: load()
  Process {
    id: lister
    command: ["atomos-keyboard-language", "list"]
    property string collected: ""
    stdout: SplitParser { onRead: function(line) { lister.collected += line + "\n" } }
    onExited: {
      var out = []
      var lines = lister.collected.split("\n")
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].trim()) continue
        try { out.push(JSON.parse(lines[i])) } catch (e) {}
      }
      page.languages = out
      page.ready = true
    }
  }

  function pick(lang) {
    if (page.busy !== "" || lang.current) return
    page.failed = ""
    page.busy = lang.code
    if (lang.downloaded) {
      page.busyWhat = "use"
      worker.command = ["atomos-keyboard-language", "use", lang.code]
    } else {
      page.busyWhat = "download"
      worker.command = ["sh", "-c", "atomos-keyboard-language download \"$1\" && exec atomos-keyboard-language use \"$1\"",
                        "atomos-keyboard-language", lang.code]
    }
    worker.running = true
  }
  Process {
    id: worker
    onExited: function(code) {
      if (code !== 0) page.failed = page.busy
      page.busy = ""
      page.busyWhat = ""
      page.load()
    }
  }

  function stateOf(lang) {
    if (lang.code === page.busy) return Commons.I18n.t(page.busyWhat === "download" ? "settings.kbDownloading" : "settings.kbSwitching")
    if (lang.code === page.failed) return Commons.I18n.t("settings.kbFailed")
    if (lang.builtin) return Commons.I18n.t("settings.kbBuiltIn")
    return lang.downloaded ? Commons.I18n.t("settings.kbDownloaded") : Commons.I18n.t("settings.kbDownload")
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    SettingsBox {
      settings: page.settings
      width: parent.width
      Repeater {
        model: page.languages
        SettingsItem {
          required property var modelData
          required property int index
          settings: page.settings
          first: index === 0
          label: modelData.name
          detail: modelData.english
          value: page.stateOf(modelData)
          checked: modelData.current
          trailingGlyph: !modelData.downloaded && modelData.code !== page.busy ? "󰇚" : ""
          usable: page.busy === ""
          onActivated: page.pick(modelData)
        }
      }
    }

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: Commons.I18n.t("settings.kbLanguagesInfo")
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      lineHeight: 1.15
    }
  }
}
