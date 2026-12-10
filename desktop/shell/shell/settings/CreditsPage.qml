import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › About › Credits. Everyone whose work atomOS is made of:
// the icons, fonts, themes and wallpapers, the system underneath and the web
// apps, each with what it does here, its licence and where it lives. Read
// from /usr/share/atomos/credits.json, which the package ships, so a new
// asset is credited by adding a line there. A tap anywhere on a row opens
// its link; a group may have a link of its own (atomOS: atomProjects' page).
Item {
  id: page

  property var settings: null
  property var groups: []

  width: parent ? parent.width : 0
  height: column.height

  FileView {
    path: "/usr/share/atomos/credits.json"
    printErrors: false
    onLoaded: { try { page.groups = JSON.parse(text()) } catch (e) { page.groups = [] } }
  }

  function open(link) {
    if (link) Quickshell.execDetached(["xdg-open", "https://" + link])
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(18)

    Repeater {
      model: page.groups
      Column {
        id: group
        required property var modelData
        width: column.width
        spacing: Style.space(6)

        Text {
          text: group.modelData.group
          color: group.modelData.link ? Commons.Color.accent : (settings ? settings.dim : "gray")
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
          leftPadding: Style.space(4)
          MouseArea {
            anchors.fill: parent
            anchors.margins: -Style.space(8)
            enabled: !!group.modelData.link
            onClicked: page.open(group.modelData.link)
          }
        }

        Rectangle {
          width: group.width
          height: items.height + 2
          color: settings ? settings.fill : "transparent"
          border.width: 1
          border.color: settings ? settings.line : "gray"

          Column {
            id: items
            x: 1; y: 1
            width: parent.width - 2
            Repeater {
              model: group.modelData.items
              Item {
                id: row
                required property var modelData
                required property int index
                width: items.width
                height: texts.height + Style.space(20)
                MouseArea {
                  anchors.fill: parent
                  enabled: !!row.modelData.link
                  onClicked: page.open(row.modelData.link)
                }
                Rectangle {
                  visible: row.index > 0
                  width: parent.width; height: 1
                  color: Util.alpha(settings ? settings.text : "white", 0.07)
                }
                Column {
                  id: texts
                  x: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - Style.space(28) - licence.width - Style.space(12)
                  spacing: Style.space(2)
                  Text {
                    width: parent.width
                    text: row.modelData.name
                    color: settings ? settings.text : "white"
                    font.family: Style.font.family
                    font.pixelSize: Style.font.subtitle
                    wrapMode: Text.Wrap
                  }
                  Text {
                    width: parent.width
                    text: row.modelData.what
                    color: settings ? settings.dim : "gray"
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    wrapMode: Text.Wrap
                  }
                  Text {
                    text: row.modelData.link
                    color: Commons.Color.accent
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    MouseArea {
                      anchors.fill: parent
                      anchors.margins: -Style.space(6)
                      onClicked: page.open(row.modelData.link)
                    }
                  }
                }
                Text {
                  id: licence
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.min(implicitWidth, row.width * 0.32)
                  horizontalAlignment: Text.AlignRight
                  wrapMode: Text.Wrap
                  text: row.modelData.licence
                  color: settings ? settings.dim : "gray"
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
              }
            }
          }
        }
      }
    }
  }
}
