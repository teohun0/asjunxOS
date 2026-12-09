import QtQuick
import Quickshell
import Quickshell.Io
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
// With no app in front (the home screen) the buttons stay, dimmed, and the
// name "Home" is a menu: add widgets, change the wallpaper, and how often the
// website wallpaper is taken again.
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

  // ---------------------------------------------------- the Home menu
  property bool menuOpen: false
  property bool refreshOpen: false
  function close() { menuOpen = false; refreshOpen = false }
  onToplevelChanged: if (toplevel) close()
  // How often the website wallpaper is taken again (asjunx-web refresh):
  // "live", or seconds; read as the menu opens.
  property string refresh: ""
  readonly property var refreshChoices: ["10", "30", "60", "300", "900", "live"]
  function refreshLabel(v) {
    if (v === "live") return Commons.I18n.t("atom.refreshLive")
    var n = parseInt(v)
    if (n < 60) return Commons.I18n.t("atom.refreshSeconds").replace("%1", n)
    if (n === 60) return Commons.I18n.t("atom.refreshMinute")
    return Commons.I18n.t("atom.refreshMinutes").replace("%1", Math.round(n / 60))
  }
  Process {
    id: refreshRead
    command: ["/usr/libexec/asjunx-web", "refresh"]
    stdout: StdioCollector { onStreamFinished: root.refresh = String(text).trim() }
  }
  function openMenu() {
    if (root.toplevel) return
    root.refreshOpen = false
    root.menuOpen = !root.menuOpen
    if (root.menuOpen) refreshRead.running = true
  }
  function choose(action) {
    root.close()
    if (!root.bar) return
    if (action === "widgets") root.bar.run("omarchy-shell atom.widgets open home")
    else if (action === "wallpaper") root.bar.run("uwsm-app -- /usr/libexec/asjunx-web settings")
  }
  function setRefresh(v) {
    root.refresh = v
    root.close()
    if (root.bar) root.bar.run("/usr/libexec/asjunx-web refresh " + v)
  }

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

    Item {
      id: titleCell
      anchors.verticalCenter: parent.verticalCenter
      width: titleRow.width + Style.space(8)
      height: root.barSize
      Rectangle {
        anchors.centerIn: parent
        width: parent.width + Style.space(8); height: root.button - Style.space(4)
        radius: Style.space(6)
        visible: !root.toplevel
        color: Util.alpha(root.fg, titleTap.pressed || root.menuOpen ? 0.14 : 0)
      }
      Row {
        id: titleRow
        anchors.verticalCenter: parent.verticalCenter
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
        }
        // On the home screen the name opens its menu: a caret says so.
        Text {
          visible: !root.toplevel
          anchors.verticalCenter: parent.verticalCenter
          text: root.menuOpen ? "expand_less" : "expand_more"
          font.family: "Material Symbols Rounded"
          font.pixelSize: Math.round(root.barSize * 0.5)
          color: root.fg
        }
      }
      MouseArea {
        id: titleTap
        anchors.fill: parent
        enabled: !root.toplevel
        onClicked: root.openMenu()
      }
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

  PopupCard {
    id: homeMenu
    anchorItem: titleCell
    bar: root.bar
    owner: root
    open: root.menuOpen
    contentWidth: homeMenu.fittedContentWidth(Style.space(300))
    contentHeight: homeMenu.fittedContentHeight(menuColumn.implicitHeight)

    Column {
      id: menuColumn
      anchors.fill: parent
      spacing: Style.space(2)
      // The menu, or the update choices in its place.
      PopupMenuRow { visible: !root.refreshOpen; text: Commons.I18n.t("atom.addWidgets"); onTriggered: root.choose("widgets") }
      PopupMenuRow { visible: !root.refreshOpen; text: Commons.I18n.t("atom.changeWallpaper"); onTriggered: root.choose("wallpaper") }
      PopupMenuRow {
        visible: !root.refreshOpen
        text: Commons.I18n.t("atom.wallpaperRefresh") + (root.refresh ? "  ·  " + root.refreshLabel(root.refresh) : "")
        onTriggered: root.refreshOpen = true
      }
      Repeater {
        model: root.refreshOpen ? root.refreshChoices : []
        PopupMenuRow {
          required property var modelData
          text: root.refreshLabel(modelData)
          checked: root.refresh === modelData
          onTriggered: root.setRefresh(modelData)
        }
      }
    }
  }
}
