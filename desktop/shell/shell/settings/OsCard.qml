import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS: the system's own card, as About and Software Update show it: the
// release's element in a periodic-table square (each release line is named
// after one, Hydrogen first, its proton number the version's first part),
// its name and version, what it is, and in a line what this version changed.
// `element` is an about.json (/usr/share/atomos/about.json for the installed
// system, or what an update says about itself); `version` is shown as it is
// given (OsCard.pretty makes one of a package version).
Rectangle {
  id: card

  property var settings: null
  property var element: ({})
  property string version: ""
  // A line under the name in place of what the element is (Software Update:
  // "atomOS is up to date", or the update's size).
  property string subtitle: ""
  property bool showProperties: true

  // The name the release has on GitHub, when atomos-update read it
  // ("atomOS Hydrogen 1.1.2"); else "atomOS <element> <version>".
  property string name: ""

  // 1.0.13-1 is "1.0.13", and so is a build of main after it
  // (1.0.13.r4.gabc1234-1): a version is called by its release, as GitHub
  // names it, never by a build number. The exact build is in About.
  function pretty(v) {
    v = String(v || "").replace(/-[0-9]+$/, "")
    return v.replace(/\.r[0-9]+\.g[0-9a-f]+$/, "")
  }

  width: parent ? parent.width : 0
  height: cardRow.height + Style.space(36)
  color: settings ? settings.fill : "transparent"
  border.width: 1
  border.color: settings ? settings.line : "gray"

  Row {
    id: cardRow
    x: Style.space(18); y: Style.space(18)
    width: parent.width - Style.space(36)
    spacing: Style.space(20)

    // The periodic table's square.
    Rectangle {
      id: tile
      width: Style.space(96); height: width
      color: Commons.Color.accent
      Text {
        x: Style.space(8); y: Style.space(6)
        text: card.element.number || ""
        color: Commons.Color.background
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }
      Text {
        anchors.centerIn: parent
        text: card.element.symbol || ""
        color: Commons.Color.background
        font.family: Style.font.family
        font.pixelSize: Style.space(44)
        font.weight: Font.DemiBold
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(5)
        text: card.element.mass || ""
        color: Commons.Color.background
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }

    Column {
      width: cardRow.width - tile.width - cardRow.spacing
      spacing: Style.space(8)
      Text {
        width: parent.width
        wrapMode: Text.Wrap
        text: card.name !== "" ? card.name : "atomOS " + (card.element.name || "") + (card.version ? " " + card.version : "")
        color: card.settings ? card.settings.text : "white"
        font.family: Style.font.family
        font.pixelSize: Style.font.title + 4
        font.weight: Font.DemiBold
      }
      Text {
        width: parent.width
        visible: card.subtitle !== ""
        wrapMode: Text.Wrap
        text: card.subtitle
        color: card.settings ? card.settings.text : "white"
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.weight: Font.DemiBold
      }
      Text {
        width: parent.width
        visible: card.showProperties && !!card.element.properties
        wrapMode: Text.Wrap
        text: card.element.properties || ""
        color: card.settings ? card.settings.dim : "gray"
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        lineHeight: 1.15
      }
      Text {
        width: parent.width
        wrapMode: Text.Wrap
        visible: !!card.element.changes
        text: card.element.changes || ""
        color: card.settings ? card.settings.text : "white"
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        lineHeight: 1.15
      }
    }
  }
}
