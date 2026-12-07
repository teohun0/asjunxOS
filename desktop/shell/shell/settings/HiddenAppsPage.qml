import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Apps › Hidden Apps: the apps taken out of view (the
// dock's and the App Library's Remove from View), each with Show to put it
// back. ~/.config/atomos/hidden-apps, which the App Library watches.
Item {
  id: page

  property var settings: null
  width: parent ? parent.width : 0
  height: column.height

  property var ids: []
  FileView {
    id: file
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/hidden-apps"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: page.ids = String(text()).split("\n").map(function(l) { return l.trim() }).filter(function(l) { return l !== "" })
    onLoadFailed: page.ids = []
  }
  function show(id) {
    var rest = page.ids.filter(function(other) { return other !== id })
    page.ids = rest
    file.setText(rest.join("\n") + (rest.length ? "\n" : ""))
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: page.ids.length ? Commons.I18n.t("atom.hiddenAppsDetail") : Commons.I18n.t("atom.hiddenAppsNone")
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    SettingsBox {
      visible: page.ids.length > 0
      settings: page.settings
      width: parent.width
      Repeater {
        model: page.ids
        SettingsItem {
          required property var modelData
          required property int index
          readonly property var entry: DesktopEntries.byId(modelData)
          settings: page.settings
          first: index === 0
          label: entry ? entry.name : modelData
          value: Commons.I18n.t("atom.showApp")
          opens: true
          onActivated: page.show(modelData)
        }
      }
    }
  }
}
