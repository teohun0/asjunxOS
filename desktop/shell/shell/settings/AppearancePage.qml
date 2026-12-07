import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Appearance. Neo-Brutalism is the look; what changes is
// light or dark, shown as the system looks in each (the pictures setup
// shows), as an iPad's Appearance does. The theme, background, font, icons,
// unlock look, launcher glass and branding are atomOS's own and not offered.
Item {
  id: page

  property var settings: null
  width: parent ? parent.width : 0
  height: tiles.height
  readonly property bool ready: themeName !== ""

  property string themeName: ""
  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy/current/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: page.themeName = String(text()).trim() || "neo-brutal"
    onLoadFailed: page.themeName = "neo-brutal"
  }
  property string pending: ""
  readonly property string shown: pending !== "" ? pending : themeName
  onThemeNameChanged: pending = ""
  function choose(name) {
    if (name === page.shown) return
    page.pending = name
    Quickshell.execDetached(["omarchy-theme-set", name])
  }

  Row {
    id: tiles
    width: parent.width
    spacing: Style.space(16)
    Repeater {
      model: [
        { name: "neo-brutal", label: "atom.light", picture: "/usr/share/atomos/look-light.png" },
        { name: "neo-brutal-dark", label: "atom.dark", picture: "/usr/share/atomos/look-dark.png" }
      ]
      Column {
        id: tile
        required property var modelData
        readonly property bool chosen: page.shown === modelData.name
        width: (tiles.width - tiles.spacing) / 2
        spacing: Style.space(10)
        Rectangle {
          width: parent.width
          height: Math.round(width * 0.62)
          color: page.settings ? page.settings.fill : "transparent"
          border.width: tile.chosen ? 3 : 1
          border.color: tile.chosen ? (page.settings ? page.settings.accent : "white") : (page.settings ? page.settings.line : "gray")
          Image {
            anchors.fill: parent
            anchors.margins: 6
            source: "file://" + tile.modelData.picture
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 480
          }
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Commons.I18n.t(tile.modelData.label)
          color: page.settings ? page.settings.text : "white"
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.weight: tile.chosen ? Font.DemiBold : Font.Normal
        }
        // A round mark under the chosen one, as on an iPad.
        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Style.space(22); height: width; radius: width / 2
          color: tile.chosen ? (page.settings ? page.settings.accent : "white") : "transparent"
          border.width: 2
          border.color: page.settings ? page.settings.text : "white"
          Text {
            anchors.centerIn: parent
            visible: tile.chosen
            text: "✓"
            color: Commons.Color.background
            font.pixelSize: Style.font.body
            font.bold: true
          }
        }
        TapHandler { onTapped: page.choose(tile.modelData.name) }
      }
    }
  }
}
