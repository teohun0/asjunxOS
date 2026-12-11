import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// atomOS: the dock, always on screen at the bottom, as on a Mac. Apps open
// full screen above it (labwc's window rules keep them between the top bar
// and the dock), and Home sends them down into it.
//
//   - The App Library button on the left opens every app.
//   - Kept apps follow, then any other running app. A dot marks a running app.
//   - Tapping an app opens it; tapping the app in front sends it down; tapping
//     one that is down brings it back.
//   - Holding an app is its right click: a menu to open or quit it, keep it
//     in the dock or take it out, or remove it from view (hidden from the
//     dock and the App Library, not uninstalled; Settings › Apps › Hidden
//     Apps brings it back).
//
// The kept apps come from shell.json's "atomDock": { "pinned": [...] }, by
// desktop id. It gets out of the way of the on-screen keyboard.
Scope {
  id: root

  property var shell: null
  property var appLibrary: null

  readonly property var config: shell && shell.shellConfig && shell.shellConfig.atomDock ? shell.shellConfig.atomDock : ({})
  readonly property var defaultPinned: ["folio", "firefox", "atomos-calendar", "atomos-music", "os.atom.store", "foot", "org.omarchy.settings"]
  readonly property var pinnedIds: Array.isArray(config.pinned) ? config.pinned : defaultPinned
  readonly property bool hidden: !!shell && shell.keyboardVisible

  // Whether anything hides the home screen: a full-screen app, or the App
  // Library. The website wallpaper (asjunx-web) rests meanwhile.
  readonly property bool covered: {
    if (shell && shell.launcher && shell.launcher.opened) return true
    var all = ToplevelManager.toplevels.values
    for (var i = 0; i < all.length; i++)
      if (!all[i].minimized && (all[i].maximized || all[i].fullscreen)) return true
    return false
  }
  onCoveredChanged: Quickshell.execDetached(["sh", "-c", covered
    ? "mkdir -p \"$XDG_RUNTIME_DIR/asjunx\" && : > \"$XDG_RUNTIME_DIR/asjunx/desktop-covered\""
    : "rm -f \"$XDG_RUNTIME_DIR/asjunx/desktop-covered\""])

  // The app whose close badge is showing, by desktop id.
  property string quitting: ""

  readonly property int iconSize: Math.round(Style.space(52))
  readonly property int slot: iconSize + Style.space(14)
  readonly property int dockHeight: slot + Style.space(18)

  function entryFor(appId) {
    if (!appId) return null
    return DesktopEntries.byId(appId) || DesktopEntries.heuristicLookup(appId)
  }

  // Windows of an app. Windows with a parent (dialogs) go with it but are
  // never counted on their own.
  function windowsFor(id) {
    var out = []
    var all = ToplevelManager.toplevels.values
    for (var i = 0; i < all.length; i++) {
      var entry = entryFor(all[i].appId)
      if ((entry ? entry.id : all[i].appId) === id) out.push(all[i])
    }
    return out
  }

  readonly property var items: {
    var windows = ToplevelManager.toplevels.values
    var apps = DesktopEntries.applications.values.length
    var out = []
    var seen = {}
    for (var i = 0; i < pinnedIds.length; i++) {
      var entry = DesktopEntries.byId(pinnedIds[i])
      if (!entry || seen[entry.id]) continue
      seen[entry.id] = true
      out.push({ id: entry.id, name: entry.name, icon: entry.icon, pinned: true })
    }
    for (var j = 0; j < windows.length; j++) {
      var w = windows[j]
      if (w.parent) continue
      var e = entryFor(w.appId)
      var id = e ? e.id : w.appId
      if (!id || seen[id]) continue
      seen[id] = true
      out.push({ id: id, name: e ? e.name : (w.title || w.appId), icon: e ? e.icon : w.appId, pinned: false })
    }
    return out
  }

  // ORIGIN: where the app's icon is on screen, for the pop-up as it opens.
  function tap(item, origin) {
    root.quitting = ""
    var wins = windowsFor(item.id)
    if (wins.length === 0) {
      if (shell && shell.launcher && shell.launcher.opened) shell.launcher.close()
      if (appLibrary) appLibrary.launch(item.id, item.name, origin)
      return
    }
    var front = null
    for (var i = 0; i < wins.length; i++) if (wins[i].activated && !wins[i].minimized) front = wins[i]
    if (front && !(shell && shell.launcher && shell.launcher.opened)) {
      for (var k = 0; k < wins.length; k++) wins[k].minimized = true
      return
    }
    if (shell && shell.launcher && shell.launcher.opened) shell.launcher.close()
    for (var m = 0; m < wins.length; m++) if (wins[m].minimized) wins[m].minimized = false
    wins[wins.length - 1].activate()
  }

  // Kept in the dock or not (shell.json's atomDock.pinned); the App
  // Library's menu asks the same (Launcher's `dock`).
  function isPinned(id) { return pinnedIds.indexOf(String(id || "")) >= 0 }
  function setPinned(id, on) {
    id = String(id || "")
    if (!id || !shell || typeof shell.mutateShellConfig !== "function") return
    var list = pinnedIds.slice()
    var at = list.indexOf(id)
    if (on && at < 0) list.push(id)
    else if (!on && at >= 0) list.splice(at, 1)
    else return
    shell.mutateShellConfig(function(config) {
      config.atomDock = config.atomDock || {}
      config.atomDock.pinned = list
    })
  }
  function launchEntry(app, origin) {
    if (!app) return
    root.tap({ id: String(app.id || ""), name: appLibrary ? appLibrary.entryName(app) : String(app.name || "") }, origin)
  }
  // Where ITEM's middle is on the screen: the dock sits at the bottom, full width.
  function screenPoint(item) {
    if (!item || !item.Window || !item.Window.window) return null
    var p = item.mapToItem(null, item.width / 2, item.height / 2)
    var win = item.Window.window
    var screenHeight = item.Screen.height > 0 ? item.Screen.height : win.height
    return { x: p.x, y: screenHeight - win.height + p.y }
  }
  // Out of view: out of the dock and the App Library (AppLibrary.hideApp).
  function removeFromView(id) {
    root.setPinned(id, false)
    if (appLibrary) appLibrary.hideApp(id)
  }

  // The menu a hold opens: which app, and where its icon is on screen.
  property var menuItem: null
  property real menuX: 0
  function openMenu(item, x) {
    root.quitting = ""
    root.menuItem = item
    root.menuX = x
  }
  readonly property var menuEntries: {
    var item = root.menuItem
    if (!item) return []
    var running = root.windowsFor(item.id).length > 0
    var out = [{ id: running ? "show" : "open", text: Commons.I18n.t(running ? "atom.dockShow" : "atom.dockOpen") }]
    if (running) out.push({ id: "quit", text: Commons.I18n.t("atom.dockQuit") })
    out.push({ id: "pin", text: Commons.I18n.t(root.isPinned(item.id) ? "dock.removeFromDock" : "dock.keepInDock") })
    out.push({ id: "hide", text: Commons.I18n.t("atom.removeFromView"), danger: true })
    return out
  }
  function menuChoose(choice) {
    var item = root.menuItem
    root.menuItem = null
    if (!item) return
    if (choice === "open" || choice === "show") root.tap(item)
    else if (choice === "quit") root.quit(item.id)
    else if (choice === "pin") root.setPinned(item.id, !root.isPinned(item.id))
    else if (choice === "hide") root.removeFromView(item.id)
  }

  function quit(id) {
    // A hibernated app is woken first, so it can close its windows itself.
    if (shell && shell.hibernation) shell.hibernation.wake(id)
    var wins = windowsFor(id)
    for (var i = 0; i < wins.length; i++) wins[i].close()
    root.quitting = ""
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData
      screen: modelData

      anchors { left: true; right: true; bottom: true }
      implicitHeight: root.dockHeight
      exclusiveZone: root.hidden ? 0 : root.dockHeight
      visible: !root.hidden
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.namespace: "atom-dock"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      // A tap on the empty strip puts a close badge away.
      MouseArea { anchors.fill: parent; onClicked: root.quitting = "" }

      // Neo-Brutal: a flat slab with a hard outline and a hard shadow.
      Rectangle {
        x: pill.x + Style.space(6); y: pill.y + Style.space(6)
        width: pill.width; height: pill.height
        radius: pill.radius
        color: Commons.Color.foreground
      }
      Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Style.space(3)
        height: root.slot + Style.space(8)
        width: row.width + Style.space(16)
        radius: Style.space(14)
        color: Commons.Color.background
        border.width: 3
        border.color: Commons.Color.foreground

        Row {
          id: row
          anchors.centerIn: parent
          spacing: Style.space(2)

          // The App Library.
          Item {
            width: root.slot; height: root.slot
            Rectangle {
              anchors.centerIn: parent
              width: root.iconSize; height: root.iconSize
              radius: root.iconSize * 0.16
              color: Commons.Color.accent
              border.width: 3
              border.color: Commons.Color.foreground
              Text {
                anchors.centerIn: parent
                text: "apps"
                font.family: "Material Symbols Rounded"
                font.pixelSize: root.iconSize * 0.56
                color: "#000000"
              }
            }
            MouseArea {
              anchors.fill: parent
              onClicked: { root.quitting = ""; if (root.shell && root.shell.launcher) root.shell.launcher.toggle() }
            }
          }

          Rectangle {
            width: 3; height: root.iconSize * 0.7
            anchors.verticalCenter: parent.verticalCenter
            color: Commons.Color.foreground
          }

          Repeater {
            model: root.items
            Item {
              id: cell
              required property var modelData
              readonly property var wins: { var r = ToplevelManager.toplevels.values.length; return root.windowsFor(modelData.id) }
              readonly property bool running: wins.length > 0
              readonly property bool down: running && wins.every(function(w) { return w.minimized })
              width: root.slot; height: root.slot

              Image {
                id: icon
                anchors.centerIn: parent
                width: root.iconSize; height: root.iconSize
                sourceSize.width: root.iconSize * 2; sourceSize.height: root.iconSize * 2
                source: root.appLibrary ? root.appLibrary.iconSource(cell.modelData.icon) : Quickshell.iconPath(cell.modelData.icon, true)
                smooth: true
                scale: press.pressed ? 0.92 : 1
                opacity: cell.down ? 0.72 : 1
                Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
              }

              Rectangle {
                visible: cell.running
                width: Style.space(5); height: width; radius: width / 2
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(1)
                color: Commons.Color.foreground
                opacity: cell.down ? 0.45 : 1
              }

              MouseArea {
                id: press
                anchors.fill: parent
                pressAndHoldInterval: 550
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) {
                  if (mouse.button === Qt.RightButton) root.openMenu(cell.modelData, cell.mapToItem(null, cell.width / 2, 0).x)
                  else root.tap(cell.modelData, root.screenPoint(cell))
                }
                onPressAndHold: root.openMenu(cell.modelData, cell.mapToItem(null, cell.width / 2, 0).x)
              }

              // Close badge: quits the app.
              Rectangle {
                visible: root.quitting === cell.modelData.id
                width: Style.space(26); height: width; radius: width / 2
                x: icon.x - width * 0.3; y: icon.y - height * 0.3
                color: Commons.Color.urgent
                Text {
                  anchors.centerIn: parent
                  text: "close"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: parent.width * 0.7
                  color: "white"
                }
                MouseArea { anchors.fill: parent; anchors.margins: -Style.space(6); onClicked: root.quit(cell.modelData.id) }
              }
            }
          }
        }
      }
    }
  }

  // The hold menu: above the icon, in the dock's slab style; a tap anywhere
  // else puts it away.
  Variants {
    model: root.menuItem ? Quickshell.screens : []
    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { left: true; right: true; top: true; bottom: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-dock-menu"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      MouseArea { anchors.fill: parent; onClicked: root.menuItem = null }

      Item {
        id: menuCard
        width: Style.space(240)
        height: menuColumn.height + Style.space(6)
        x: Math.max(Style.space(8), Math.min(parent.width - width - Style.space(8), root.menuX - width / 2))
        y: parent.height - root.dockHeight - height - Style.space(10)
        Rectangle { x: Style.space(5); y: Style.space(5); width: parent.width - Style.space(5); height: parent.height - Style.space(5); radius: Style.space(10); color: Commons.Color.foreground }
        Rectangle {
          width: parent.width - Style.space(5); height: parent.height - Style.space(5)
          radius: Style.space(10)
          color: Commons.Color.background
          border.width: 3
          border.color: Commons.Color.foreground
          clip: true
          Column {
            id: menuColumn
            width: parent.width
            Text {
              width: parent.width
              leftPadding: Style.space(14); topPadding: Style.space(10); bottomPadding: Style.space(6)
              text: root.menuItem ? root.menuItem.name : ""
              color: Commons.Color.foreground
              opacity: 0.6
              elide: Text.ElideRight
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              font.weight: Font.DemiBold
            }
            Repeater {
              model: root.menuEntries
              Rectangle {
                required property var modelData
                width: menuColumn.width
                height: Style.space(46)
                color: rowPress.pressed ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
                Rectangle { width: parent.width; height: 2; color: Commons.Color.foreground; opacity: 0.15 }
                Text {
                  x: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                  text: parent.modelData.text
                  color: parent.modelData.danger ? Commons.Color.urgent : Commons.Color.foreground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.subtitle
                  font.weight: Font.DemiBold
                }
                MouseArea { id: rowPress; anchors.fill: parent; onClicked: root.menuChoose(parent.modelData.id) }
              }
            }
          }
        }
      }
    }
  }
}
