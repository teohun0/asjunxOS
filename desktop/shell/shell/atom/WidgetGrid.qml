import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "widgets"
import "WidgetPlacement.js" as Placement

// atomOS: the widgets placed on one surface. In the notification center
// they sit in a flow. On the home screen (`free`) each sits where it was put
// (WidgetPlacement.js): a hold on a widget starts editing, as an iPad's edit
// mode does (each wobbles, with a remove badge), and a widget is then
// dragged anywhere on the home screen and stays where it is let go. A tap on
// a badge takes that widget away; Done (or a tap beside them) ends it.
Item {
  id: grid

  property var widgets: null          // the service (Widgets.qml)
  property string target: "home"
  property var stats: null
  property bool editing: false
  // Free placement (the home screen): the grid is the room widgets move in.
  property bool free: false
  readonly property var placed: widgets ? (widgets.placed[target] || []) : []
  readonly property real unit: Style.space(164)
  readonly property real gap: Style.space(16)
  readonly property var spots: free ? Placement.layout(placed, width, height, unit, gap) : []
  implicitHeight: free ? height : flow.height
  implicitWidth: free ? width : flow.width

  // One widget: the card, its wobble and remove badge while editing, and
  // (placed freely) the drag that moves it.
  component Slot: Item {
    id: slot
    required property var modelData
    required property int index
    readonly property var spec: grid.widgets ? grid.widgets.find(modelData.id) : null
    // While a finger moves it: how far from where it sits.
    property real dx: 0
    property real dy: 0
    property bool dragging: false
    width: loader.item ? loader.item.width : 0
    height: loader.item ? loader.item.height : 0
    visible: !!spec
    z: dragging ? 10 : 0
    scale: dragging ? 1.04 : 1
    Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

    Loader {
      id: loader
      source: slot.spec ? slot.spec.source : ""
      onLoaded: {
        if (item.stats !== undefined) item.stats = Qt.binding(function() { return grid.stats })
        if (item.size !== undefined) item.size = slot.modelData.size || "small"
        if (item.held !== undefined) item.held.connect(function() { grid.editing = true })
      }
    }
    // A wobble while editing, as an iPad's (still while it is dragged).
    SequentialAnimation on rotation {
      running: grid.editing && !slot.dragging
      loops: Animation.Infinite
      NumberAnimation { to: 1.2; duration: 110 }
      NumberAnimation { to: -1.2; duration: 220 }
      NumberAnimation { to: 0; duration: 110 }
      onStopped: slot.rotation = 0
    }
    // Editing on the home screen: drag it anywhere; it stays where let go.
    MouseArea {
      anchors.fill: parent
      enabled: grid.free && grid.editing
      visible: enabled
      preventStealing: true
      property real startX: 0
      property real startY: 0
      onPressed: function(mouse) {
        var p = mapToItem(grid, mouse.x, mouse.y)
        startX = p.x; startY = p.y
        slot.dragging = true
      }
      onPositionChanged: function(mouse) {
        if (!slot.dragging) return
        var p = mapToItem(grid, mouse.x, mouse.y)
        slot.dx = p.x - startX
        slot.dy = p.y - startY
      }
      onReleased: grid.drop(slot)
      onCanceled: grid.drop(slot)
    }
    Rectangle {
      visible: grid.editing
      z: 2
      width: Style.space(30); height: width; radius: width / 2
      x: -width / 3; y: -height / 3
      color: Commons.Color.urgent
      border.width: 2
      border.color: Commons.Color.foreground
      Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: 3; color: "white" }
      MouseArea { anchors.fill: parent; anchors.margins: -Style.space(6); onClicked: grid.widgets.remove(grid.target, slot.index) }
    }
  }

  // Where a dragged widget was let go is kept, as a share of the room.
  function drop(slot) {
    if (!slot.dragging) return
    var spot = grid.spots[slot.index]
    slot.dragging = false
    if (spot && (Math.abs(slot.dx) > 2 || Math.abs(slot.dy) > 2) && grid.widgets) {
      var at = Placement.share(spot.x + slot.dx, spot.y + slot.dy, spot.w, spot.h, grid.width, grid.height)
      grid.widgets.move(grid.target, slot.index, at.x, at.y)
    }
    slot.dx = 0
    slot.dy = 0
  }

  // The notification center: a flow.
  Flow {
    id: flow
    visible: !grid.free
    width: grid.width
    spacing: grid.gap
    Repeater {
      model: grid.free ? [] : grid.placed
      Slot {}
    }
  }

  // The home screen: each where it was put.
  Repeater {
    model: grid.free ? grid.placed : []
    Slot {
      id: placedSlot
      readonly property var spot: grid.spots[index] || ({ x: 0, y: 0 })
      x: Math.max(0, Math.min(grid.width - width, spot.x + dx))
      y: Math.max(0, Math.min(grid.height - height, spot.y + dy))
    }
  }
}
