import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// atomOS: Night Light, an orange filter over the whole screen that cuts the
// blue. It is a see-through layer the compositor draws on top, so it works
// on every display, where Omarchy's (hyprsunset, gamma tables) needs Hyprland
// and a display that takes gamma tables, which the iPad's does not.
//
// ~/.config/asjunx/nightlight.json:
//   { "enabled": false,          on now (the control center's tile, Settings)
//     "intensity": 0.5,          0 (faint) .. 1 (strong)
//     "schedule": false,         on by itself between `from` and `to`
//     "from": "20:00", "to": "07:00" }
//
// It is on while `enabled`, or while the schedule's hours run. Taps pass
// through it. `omarchy-shell atom.nightlight toggle|on|off|status`.
Scope {
  id: root

  property bool enabled: false
  property real intensity: 0.5
  property bool schedule: false
  property string from: "20:00"
  property string to: "07:00"
  property bool inHours: false

  readonly property bool active: enabled || (schedule && inHours)
  readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/asjunx/nightlight.json"

  function minutes(text) {
    var m = /^(\d{1,2}):(\d{2})$/.exec(String(text || ""))
    return m ? (Number(m[1]) % 24) * 60 + Number(m[2]) % 60 : -1
  }
  function checkHours() {
    var a = minutes(from), b = minutes(to)
    if (a < 0 || b < 0 || a === b) { inHours = false; return }
    var now = new Date()
    var t = now.getHours() * 60 + now.getMinutes()
    inHours = a < b ? (t >= a && t < b) : (t >= a || t < b)
  }

  function save() {
    file.setText(JSON.stringify({ enabled: enabled, intensity: Math.round(intensity * 100) / 100,
                                  schedule: schedule, from: from, to: to }, null, 2) + "\n")
  }
  function set(key, value) {
    root[key] = value
    checkHours()
    save()
  }
  function toggle() { set("enabled", !active) }

  FileView {
    id: file
    path: root.path
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var c = JSON.parse(text())
        root.enabled = !!c.enabled
        root.intensity = Math.max(0, Math.min(1, Number(c.intensity === undefined ? 0.5 : c.intensity)))
        root.schedule = !!c.schedule
        if (c.from) root.from = String(c.from)
        if (c.to) root.to = String(c.to)
        root.checkHours()
      } catch (e) {}
    }
  }

  Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.checkHours() }

  IpcHandler {
    target: "atom.nightlight"
    function toggle(): void { root.toggle() }
    function on(): void { root.set("enabled", true) }
    function off(): void { root.set("enabled", false); if (root.schedule && root.inHours) root.set("schedule", false) }
    function status(): string { return JSON.stringify({ enabled: root.active, intensity: root.intensity, schedule: root.schedule, from: root.from, to: root.to }) }
  }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      required property var modelData
      screen: modelData
      visible: root.active || fade.running || filter.opacity > 0
      anchors { left: true; right: true; top: true; bottom: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-nightlight"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      // Every tap goes through to what is underneath.
      mask: Region {}

      Rectangle {
        id: filter
        anchors.fill: parent
        // Warm orange; stronger takes out more blue.
        color: Qt.rgba(1.0, 0.42, 0.0, 1)
        opacity: root.active ? 0.10 + 0.32 * root.intensity : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 900; easing.type: Easing.InOutQuad } }
      }
    }
  }
}
