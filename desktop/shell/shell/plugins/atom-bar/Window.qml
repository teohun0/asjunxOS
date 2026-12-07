import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// atomOS: the controls of the app in front, always in the top bar, since apps
// open full screen with no title bar of their own: its name, then
//   - minimise: down to the dock (Home does this for every app),
//   - left half / right half (Split View),
//   - full screen / back to a window,
//   - close.
// With no app in front (the home screen) the buttons stay, dimmed.
BarWidget {
  id: root
  moduleName: "atom.window"

  readonly property var toplevel: {
    var t = ToplevelManager.activeToplevel
    return t && !t.minimized ? t : null
  }
  readonly property var entry: toplevel ? (DesktopEntries.byId(toplevel.appId) || DesktopEntries.heuristicLookup(toplevel.appId)) : null
  readonly property string title: toplevel ? (entry ? entry.name : (toplevel.title || toplevel.appId || "")) : Commons.I18n.t("atom.home")
  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  readonly property int button: Math.round(barSize * 0.86)

  implicitHeight: barSize
  implicitWidth: vertical ? 0 : row.implicitWidth + Style.space(8)
  visible: !vertical

  // Keys go to the window in front, since the bar never takes the keyboard.
  function keys(args) {
    if (bar) bar.run("sh -c '[ -x /usr/libexec/omarchy-wtype ] && exec /usr/libexec/omarchy-wtype " + args + " || exec wtype " + args + "'")
  }

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter
    x: Style.space(6)
    spacing: Style.space(2)

    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, Style.space(220))
      elide: Text.ElideRight
      text: root.title
      font.family: Style.font.family
      font.pixelSize: Style.font.title
      font.weight: Font.DemiBold
      color: root.fg
      rightPadding: Style.space(8)
    }

    Repeater {
      model: [
        { glyph: "minimize", tip: "Send to the dock", act: "min" },
        { glyph: "left_panel_open", tip: "Left half", act: "left" },
        { glyph: "right_panel_open", tip: "Right half", act: "right" },
        { glyph: "fullscreen", tip: "Full screen", act: "max" },
        { glyph: "close", tip: "Close", act: "close" }
      ]
      Item {
        id: cell
        required property var modelData
        width: root.button; height: root.barSize
        readonly property bool enabled: !!root.toplevel
        Rectangle {
          anchors.centerIn: parent
          width: root.button - Style.space(4); height: width
          radius: width / 2
          color: cell.modelData.act === "close" && tap.pressed ? Commons.Color.urgent : Util.alpha(root.fg, tap.pressed ? 0.18 : 0)
        }
        Text {
          anchors.centerIn: parent
          text: cell.modelData.act === "max" && root.toplevel && root.toplevel.maximized ? "fullscreen_exit" : cell.modelData.glyph
          font.family: "Material Symbols Rounded"
          font.pixelSize: Math.round(root.barSize * 0.52)
          color: root.fg
          opacity: cell.enabled ? 0.92 : 0.3
        }
        MouseArea {
          id: tap
          anchors.fill: parent
          enabled: cell.enabled
          onClicked: {
            var t = root.toplevel
            if (!t) return
            var a = cell.modelData.act
            if (a === "min") t.minimized = true
            else if (a === "left") root.keys("-M logo -M shift -k Left -m shift -m logo")
            else if (a === "right") root.keys("-M logo -M shift -k Right -m shift -m logo")
            else if (a === "max") t.maximized = !t.maximized
            else if (a === "close") t.close()
          }
        }
      }
    }
  }
}
