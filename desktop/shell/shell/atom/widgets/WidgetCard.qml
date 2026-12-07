import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons

// atomOS: a widget's card, in the Neo-Brutal look: a slab with a hard outline
// and a hard shadow, a small title with its symbol, and the content. Small is
// a square; medium is two squares wide. A tap opens `tab` in Omactivity
// (atomos-activity), when it has one.
Item {
  id: card

  property string size: "small"
  property string title: ""
  property string glyph: ""
  property string tab: ""
  property color accent: Commons.Color.accent
  default property alias content: body.data
  // A hold: the surface it sits on offers to remove it (WidgetGrid).
  signal held()
  readonly property real unit: Style.space(164)

  implicitWidth: size === "medium" ? unit * 2 + Style.space(16) : unit
  implicitHeight: unit
  width: implicitWidth
  height: implicitHeight

  Rectangle { x: Style.space(5); y: Style.space(5); width: parent.width - Style.space(5); height: parent.height - Style.space(5); radius: Style.space(16); color: Commons.Color.foreground }
  Rectangle {
    id: slab
    width: parent.width - Style.space(5); height: parent.height - Style.space(5)
    radius: Style.space(16)
    color: Commons.Color.background
    border.width: 3
    border.color: Commons.Color.foreground
    scale: tap.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    Row {
      x: Style.space(14); y: Style.space(12)
      spacing: Style.space(6)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: card.glyph
        font.family: "Material Symbols Rounded"
        font.pixelSize: Style.font.title
        color: card.accent
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: card.title
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.weight: Font.DemiBold
        color: Commons.Color.foreground
      }
    }
    Item {
      id: body
      x: Style.space(14); y: Style.space(40)
      width: parent.width - Style.space(28)
      height: parent.height - Style.space(52)
    }
    MouseArea {
      id: tap
      anchors.fill: parent
      onClicked: if (card.tab !== "") Quickshell.execDetached(["atomos-activity", card.tab])
      onPressAndHold: card.held()
    }
  }
}
