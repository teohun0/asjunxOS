import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// This device as the system reports it: model, system, version, kernel,
// memory and storage. Nothing here is typed in; a line the system cannot
// answer is left out.
Item {
  id: page

  property var settings: null
  // Read by Settings as its window opens (Settings.qml), so the table is
  // whole when the page comes in instead of growing under the finger; read
  // again here, as storage changes.
  readonly property var facts: settings && settings.host ? settings.host.aboutFacts : []
  Component.onCompleted: if (settings && settings.host) settings.host.readAbout()
  readonly property bool ready: facts.length > 0

  width: parent ? parent.width : 0
  height: card.height + Style.space(16) + box.height

  // atomOS: a card of its own above the facts. The release's element (each
  // release line is named after one, Hydrogen first, its proton number the
  // version's first part), what it is, and in a line what this version
  // changed. /usr/share/atomos/about.json holds the words; the version is the
  // installed package's.
  property var element: ({})
  property string version: ""
  FileView {
    path: "/usr/share/atomos/about.json"
    printErrors: false
    onLoaded: { try { page.element = JSON.parse(text()) } catch (e) {} }
  }
  Process {
    running: true
    command: ["pacman", "-Q", "omarchy-a"]
    stdout: StdioCollector {
      onStreamFinished: {
        var v = String(text).trim().split(/\s+/)[1] || ""
        v = v.replace(/-[0-9]+$/, "")
        var m = /^([0-9.]+?)\.r([0-9]+)\.g[0-9a-f]+$/.exec(v)
        page.version = m ? m[1] + " (build " + m[2] + ")" : v
      }
    }
  }

  Rectangle {
    id: card
    width: page.width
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
          text: page.element.number || ""
          color: Commons.Color.background
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }
        Text {
          anchors.centerIn: parent
          text: page.element.symbol || ""
          color: Commons.Color.background
          font.family: Style.font.family
          font.pixelSize: Style.space(44)
          font.weight: Font.DemiBold
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space(5)
          text: page.element.mass || ""
          color: Commons.Color.background
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      Column {
        width: cardRow.width - tile.width - cardRow.spacing
        spacing: Style.space(8)
        Text {
          text: "atomOS " + (page.element.name || "") + (page.version ? " " + page.version : "")
          color: settings ? settings.text : "white"
          font.family: Style.font.family
          font.pixelSize: Style.font.title + 4
          font.weight: Font.DemiBold
        }
        Text {
          width: parent.width
          wrapMode: Text.Wrap
          text: page.element.properties || ""
          color: settings ? settings.dim : "gray"
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          lineHeight: 1.15
        }
        Text {
          width: parent.width
          wrapMode: Text.Wrap
          visible: !!page.element.changes
          text: page.element.changes || ""
          color: settings ? settings.text : "white"
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          lineHeight: 1.15
        }
      }
    }
  }

  Rectangle {
    id: box
    y: card.height + Style.space(16)
    width: page.width
    height: factColumn.height + 2
    color: settings ? settings.fill : "transparent"
    border.width: 1
    border.color: settings ? settings.line : "gray"
    Column {
      id: factColumn
      x: 1; y: 1
      width: parent.width - 2
      Repeater {
        model: page.facts
        Item {
          required property var modelData
          required property int index
          width: factColumn.width
          height: settings ? settings.rowHeight : 40
          Rectangle {
            visible: parent.index > 0
            width: parent.width; height: 1
            color: Util.alpha(settings ? settings.text : "white", 0.07)
          }
          Text {
            x: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            text: parent.modelData.label
            color: settings ? settings.text : "white"
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
          }
          Text {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.6)
            horizontalAlignment: Text.AlignRight
            text: parent.modelData.value
            color: settings ? settings.dim : "gray"
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
