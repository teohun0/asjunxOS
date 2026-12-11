import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "widgets"

// atomOS: the home screen's own layer, above the website wallpaper and under
// every app: the widgets placed there, each where it was put (a hold on one,
// then drag it), and a hold on an empty part of it opens the widget library. Apps cover it as they cover the wallpaper; its
// widgets sample nothing while anything covers it.
Scope {
  id: root

  property var shell: null
  property var widgets: null
  property bool covered: false

  // Named apart from WidgetGrid's own `stats`: inside the window below, a
  // binding `stats: stats` finds the grid's own property before this id
  // (the delegate's scope object comes before the file's ids), so every
  // widget on the home screen got none and showed "–" (atomOS 1.1.2).
  WidgetStats { id: homeStats; running: !root.covered && !!root.widgets && root.widgets.placed.home.length > 0 }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { left: true; right: true; top: true; bottom: true }
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.namespace: "atom-home"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      MouseArea {
        anchors.fill: parent
        pressAndHoldInterval: 600
        onPressAndHold: { home.editing = false; if (root.widgets) root.widgets.openLibrary("home") }
        onClicked: home.editing = false
      }

      // Widgets go anywhere on the home screen (WidgetGrid's free placement),
      // clear of the dock at the bottom.
      WidgetGrid {
        id: home
        x: Style.space(28)
        y: Style.space(24)
        width: parent.width - Style.space(56)
        height: parent.height - y - Style.space(24) - (root.shell ? root.shell.dockInset : 0)
        free: true
        widgets: root.widgets
        target: "home"
        stats: homeStats
      }

      // Done, while editing.
      Rectangle {
        visible: home.editing
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(20)
        width: doneLabel.implicitWidth + Style.space(28)
        height: Style.space(40)
        color: Commons.Color.accent
        border.width: 2
        border.color: Commons.Color.foreground
        Text { id: doneLabel; anchors.centerIn: parent; text: Commons.I18n.t("widgets.done"); color: Commons.Color.background; font.family: Style.font.family; font.pixelSize: Style.font.subtitle; font.weight: Font.DemiBold }
        MouseArea { anchors.fill: parent; onClicked: home.editing = false }
      }
    }
  }
}
