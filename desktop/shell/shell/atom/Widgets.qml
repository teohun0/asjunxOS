import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "widgets"
import "widgets/Catalog.js" as Catalog

// atomOS: widgets, on the home screen and in the notification center, and the
// library they are picked from (a hold on an empty part of either opens it).
//
// atomOS's own (atom/widgets: battery, battery time, processor, GPU, memory,
// storage) come first; then widgets by other developers, each a folder with a
// widget.json and its QML in /usr/share/atomos/widgets (what packages
// install) or ~/.local/share/atomos/widgets (the person's own). See
// docs/widgets.md. What sits where is ~/.config/atomos/widgets.json:
//   { "home": [{ "id": "atom.battery", "size": "small", "x": 0.5, "y": 0 }], "notifications": [...] }
// "x" and "y" (home screen only) are where it was put, as a share of the
// room; without them it takes the first free spot (WidgetPlacement.js).
Scope {
  id: root

  property var shell: null
  readonly property string configPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/widgets.json"
  readonly property string userWidgets: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/atomos/widgets"

  // ------------------------------------------------------------ placement
  property var placed: ({ home: [], notifications: [] })
  FileView {
    id: config
    path: root.configPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var d = JSON.parse(text())
        root.placed = { home: Array.isArray(d.home) ? d.home : [], notifications: Array.isArray(d.notifications) ? d.notifications : [] }
      } catch (e) {}
    }
  }
  function save(next) {
    root.placed = next
    config.setText(JSON.stringify(next, null, 2) + "\n")
  }
  function add(target, id, size) {
    var next = { home: root.placed.home.slice(), notifications: root.placed.notifications.slice() }
    next[target].push({ id: id, size: size || "small" })
    root.save(next)
  }
  function remove(target, index) {
    var next = { home: root.placed.home.slice(), notifications: root.placed.notifications.slice() }
    next[target].splice(index, 1)
    root.save(next)
  }
  // Free placement (the home screen): where a widget was let go, as a share
  // of the room (WidgetPlacement.js), kept as "x" and "y".
  function move(target, index, x, y) {
    var next = { home: root.placed.home.slice(), notifications: root.placed.notifications.slice() }
    if (!next[target] || !next[target][index]) return
    next[target][index] = Object.assign({}, next[target][index], { x: x, y: y })
    root.save(next)
  }

  // --------------------------------------------------------------- catalog
  // Widgets by other developers: widget.json beside its QML, one folder each.
  property var external: []
  function scan() { if (!scanner.running) { scanner.found = []; scanner.running = true } }
  Process {
    id: scanner
    property var found: []
    command: ["sh", "-c", "for f in /usr/share/atomos/widgets/*/widget.json \"$1\"/*/widget.json; do [ -f \"$f\" ] || continue; printf '%s\\t' \"${f%/widget.json}\"; tr -d '\\n\\t' < \"$f\"; echo; done", "atomos-widgets", root.userWidgets]
    stdout: SplitParser {
      onRead: function(line) {
        var at = String(line).indexOf("\t")
        if (at < 0) return
        var dir = line.slice(0, at)
        try {
          var w = JSON.parse(line.slice(at + 1))
          if (!w.id || !w.main || String(w.id).indexOf("atom.") === 0 || /[\/]|\.\./.test(String(w.main))) return
          scanner.found = scanner.found.concat([{
            id: String(w.id), name: String(w.name || w.id), description: String(w.description || ""),
            author: String(w.author || ""), sizes: Array.isArray(w.sizes) && w.sizes.length ? w.sizes : ["small"],
            source: "file://" + dir + "/" + w.main, external: true
          }])
        } catch (e) {}
      }
    }
    onExited: root.external = scanner.found
  }
  Component.onCompleted: scan()

  readonly property var builtIn: Catalog.BUILT_IN.map(function(w) {
    return { id: w.id, name: Commons.I18n.t(w.name), description: Commons.I18n.t(w.description), author: "atomOS",
             sizes: w.sizes, source: Qt.resolvedUrl("widgets/" + w.file), external: false }
  })
  function find(id) {
    var all = root.builtIn.concat(root.external)
    for (var i = 0; i < all.length; i++) if (all[i].id === id) return all[i]
    return null
  }

  // --------------------------------------------------------------- library
  property string libraryTarget: ""     // "", "home" or "notifications"
  function openLibrary(target) { root.scan(); root.libraryTarget = target === "notifications" ? "notifications" : "home" }
  function closeLibrary() { root.libraryTarget = "" }

  ShellIpc {
    target: "atom.widgets"
    function open(where: string): void { root.openLibrary(where) }
    function close(): void { root.closeLibrary() }
  }

  // One sampler for the library's previews, only while it shows.
  WidgetStats { id: previewStats; running: root.libraryTarget !== "" }

  Variants {
    model: root.libraryTarget !== "" ? Quickshell.screens : []
    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { left: true; right: true; top: true; bottom: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.rgba(0, 0, 0, 0.45)
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-widget-library"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

      MouseArea { anchors.fill: parent; onClicked: root.closeLibrary() }

      // The sheet: from the bottom, most of the screen.
      Rectangle {
        id: sheet
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: Math.min(parent.width - Style.space(24), Style.space(900))
        height: parent.height * 0.82
        radius: Style.space(20)
        color: Commons.Color.background
        border.width: 3
        border.color: Commons.Color.foreground
        MouseArea { anchors.fill: parent }   // taps on the sheet stay on it

        Item {
          id: header
          width: parent.width
          height: Style.space(64)
          Text {
            x: Style.space(24)
            anchors.verticalCenter: parent.verticalCenter
            text: Commons.I18n.t(root.libraryTarget === "notifications" ? "widgets.libraryNotifications" : "widgets.libraryHome")
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.title + 4
            font.weight: Font.Bold
          }
          Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(20)
            anchors.verticalCenter: parent.verticalCenter
            width: doneText.implicitWidth + Style.space(28)
            height: Style.space(40)
            color: Commons.Color.accent
            border.width: 2
            border.color: Commons.Color.foreground
            Text { id: doneText; anchors.centerIn: parent; text: Commons.I18n.t("widgets.done"); color: Commons.Color.background; font.family: Style.font.family; font.pixelSize: Style.font.subtitle; font.weight: Font.DemiBold }
            MouseArea { anchors.fill: parent; onClicked: root.closeLibrary() }
          }
        }

        Flickable {
          anchors.top: header.bottom
          anchors.bottom: parent.bottom
          width: parent.width
          contentHeight: libraryColumn.height + Style.space(32)
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: libraryColumn
            x: Style.space(24)
            width: parent.width - Style.space(48)
            spacing: Style.space(16)

            Repeater {
              model: [
                { title: "widgets.fromAtomOS", list: root.builtIn },
                { title: "widgets.fromOthers", list: root.external }
              ]
              Column {
                id: group
                required property var modelData
                width: libraryColumn.width
                spacing: Style.space(12)
                Text {
                  text: Commons.I18n.t(group.modelData.title).toUpperCase()
                  color: Commons.Color.foreground
                  opacity: 0.55
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.letterSpacing: 1.5
                }
                Text {
                  visible: group.modelData.list.length === 0
                  width: parent.width
                  wrapMode: Text.Wrap
                  text: Commons.I18n.t("widgets.noneFromOthers")
                  color: Commons.Color.foreground
                  opacity: 0.7
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
                Flow {
                  width: parent.width
                  spacing: Style.space(20)
                  Repeater {
                    model: group.modelData.list
                    Column {
                      id: entry
                      required property var modelData
                      spacing: Style.space(8)
                      width: Style.space(200)
                      // A live preview, small.
                      Item {
                        width: parent.width; height: Style.space(170)
                        Loader {
                          anchors.centerIn: parent
                          scale: Math.min(1, Style.space(170) / Math.max(1, (item ? item.height : 1)))
                          source: entry.modelData.source
                          onLoaded: {
                            if (item.stats !== undefined) item.stats = previewStats
                            if (item.size !== undefined) item.size = "small"
                            item.enabled = false
                          }
                        }
                      }
                      Text { width: parent.width; text: entry.modelData.name; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.subtitle; font.weight: Font.DemiBold; elide: Text.ElideRight }
                      Text {
                        width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                        text: entry.modelData.description + (entry.modelData.external && entry.modelData.author ? " · " + entry.modelData.author : "")
                        color: Commons.Color.foreground; opacity: 0.7
                        font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
                      }
                      Row {
                        spacing: Style.space(8)
                        Repeater {
                          model: entry.modelData.sizes
                          Rectangle {
                            required property var modelData
                            width: sizeText.implicitWidth + Style.space(24); height: Style.space(36)
                            color: "transparent"; border.width: 2; border.color: Commons.Color.foreground
                            Text {
                              id: sizeText
                              anchors.centerIn: parent
                              text: "+ " + Commons.I18n.t(parent.modelData === "medium" ? "widgets.medium" : "widgets.small")
                              color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body; font.weight: Font.DemiBold
                            }
                            MouseArea {
                              anchors.fill: parent
                              onClicked: { root.add(root.libraryTarget, entry.modelData.id, parent.modelData); root.closeLibrary() }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
