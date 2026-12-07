import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "widgets"

// atomOS: the widgets placed on one surface (the home screen or the
// notification center), in a flow. A hold on a widget shows a remove badge
// on each, as an iPad's edit mode does; a tap on one takes it away, Done (or
// a tap beside them) ends it.
Item {
  id: grid

  property var widgets: null          // the service (Widgets.qml)
  property string target: "home"
  property var stats: null
  property bool editing: false
  readonly property var placed: widgets ? (widgets.placed[target] || []) : []
  implicitHeight: flow.height
  implicitWidth: flow.width

  Flow {
    id: flow
    width: grid.width
    spacing: Style.space(16)
    Repeater {
      model: grid.placed
      Item {
        id: slot
        required property var modelData
        required property int index
        readonly property var spec: grid.widgets ? grid.widgets.find(modelData.id) : null
        width: loader.item ? loader.item.width : 0
        height: loader.item ? loader.item.height : 0
        visible: !!spec

        Loader {
          id: loader
          source: slot.spec ? slot.spec.source : ""
          onLoaded: {
            if (item.stats !== undefined) item.stats = Qt.binding(function() { return grid.stats })
            if (item.size !== undefined) item.size = slot.modelData.size || "small"
            if (item.held !== undefined) item.held.connect(function() { grid.editing = true })
          }
        }
        // A wobble while editing, as an iPad's.
        SequentialAnimation on rotation {
          running: grid.editing
          loops: Animation.Infinite
          NumberAnimation { to: 1.2; duration: 110 }
          NumberAnimation { to: -1.2; duration: 220 }
          NumberAnimation { to: 0; duration: 110 }
          onStopped: slot.rotation = 0
        }
        Rectangle {
          visible: grid.editing
          width: Style.space(30); height: width; radius: width / 2
          x: -width / 3; y: -height / 3
          color: Commons.Color.urgent
          border.width: 2
          border.color: Commons.Color.foreground
          Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: 3; color: "white" }
          MouseArea { anchors.fill: parent; anchors.margins: -Style.space(6); onClicked: grid.widgets.remove(grid.target, slot.index) }
        }
      }
    }
  }
}
