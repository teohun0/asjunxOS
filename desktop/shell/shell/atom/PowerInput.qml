import QtQuick
import Quickshell
import Quickshell.Io

// atomOS: the battery and what charges it, from sysfs, for Settings ›
// Battery and the widgets: its level and state, the power going into or out
// of it, and the power coming in from the charger. Whatever the drivers say
// is used, keyed on the supply's type, not a board:
//   - the battery's voltage_now x current_now (µV x µA) is its own power,
//   - a charger (USB, Mains, Wireless) that is online gives its voltage_now x
//     current_now, or else the current it may draw (input_current_limit,
//     current_max), shown as a limit.
// Read every few seconds while something shows it.
Item {
  id: root

  property int interval: 5000
  property bool running: true

  property int level: -1
  property string state: ""           // Charging, Discharging, Full, Not charging
  property real batteryWatts: -1       // into the battery while charging, out of it otherwise
  property real inputWatts: -1         // from the charger
  property real inputLimitAmps: -1     // what the charger may give, where no power is reported
  property bool pluggedIn: false
  property int health: -1              // full charge now against new, in percent
  readonly property bool charging: state === "Charging"

  property string batteryDir: ""
  property var chargerDirs: []
  Process {
    running: true
    command: ["sh", "-c", "for d in /sys/class/power_supply/*; do t=$(cat \"$d/type\" 2>/dev/null); echo \"$t $d\"; done"]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = String(line).trim().split(" ")
        if (parts.length < 2) return
        if (parts[0] === "Battery" && !root.batteryDir) root.batteryDir = parts[1]
        else if (["USB", "Mains", "Wireless", "USB_PD", "USB_C"].indexOf(parts[0]) >= 0) root.chargerDirs = root.chargerDirs.concat([parts[1]])
      }
    }
  }

  // One read of every value, in one process: a few small files.
  Process {
    id: reader
    command: ["sh", "-c", "b=\"$1\"; shift; for f in capacity status voltage_now current_now power_now charge_full charge_full_design energy_full energy_full_design; do printf 'b %s %s\\n' \"$f\" \"$(cat \"$b/$f\" 2>/dev/null)\"; done;" +
      " for c in \"$@\"; do for f in online voltage_now current_now input_current_limit current_max; do printf 'c %s %s\\n' \"$f\" \"$(cat \"$c/$f\" 2>/dev/null)\"; done; done", "sh", root.batteryDir].concat(root.chargerDirs)
    property var b: ({})
    property var c: []
    stdout: SplitParser {
      onRead: function(line) {
        var p = String(line).split(" ")
        if (p[0] === "b") reader.b[p[1]] = p.slice(2).join(" ").trim()
        else if (p[0] === "c") {
          if (p[1] === "online") reader.c.push({})
          if (reader.c.length) reader.c[reader.c.length - 1][p[1]] = p.slice(2).join(" ").trim()
        }
      }
    }
    onStarted: { reader.b = {}; reader.c = [] }
    onExited: root.take(reader.b, reader.c)
  }

  function num(v) { var n = Number(v); return v !== undefined && v !== "" && isFinite(n) ? n : NaN }
  function take(b, chargers) {
    var lv = parseInt(b.capacity)
    root.level = isNaN(lv) ? -1 : lv
    root.state = b.status || ""
    var w = num(b.power_now)
    if (isNaN(w)) { var v = num(b.voltage_now), i = num(b.current_now); w = isNaN(v) || isNaN(i) ? NaN : Math.abs(v * i) / 1e12 }
    else w = Math.abs(w) / 1e6
    root.batteryWatts = isNaN(w) ? -1 : w
    var full = num(b.charge_full), design = num(b.charge_full_design)
    if (isNaN(full) || isNaN(design)) { full = num(b.energy_full); design = num(b.energy_full_design) }
    root.health = !isNaN(full) && !isNaN(design) && design > 0 ? Math.round(Math.min(100, 100 * full / design)) : -1
    var input = NaN, limit = NaN, plugged = false
    for (var k = 0; k < chargers.length; k++) {
      var c = chargers[k]
      if (c.online !== "1") continue
      plugged = true
      var cv = num(c.voltage_now), ci = num(c.current_now)
      if (!isNaN(cv) && !isNaN(ci) && cv > 0 && Math.abs(ci) > 0) input = (isNaN(input) ? 0 : input) + Math.abs(cv * ci) / 1e12
      var cl = num(c.input_current_limit)
      if (isNaN(cl)) cl = num(c.current_max)
      if (!isNaN(cl) && cl > 0) limit = Math.max(isNaN(limit) ? 0 : limit, cl / 1e6)
    }
    root.pluggedIn = plugged || root.state === "Charging" || root.state === "Full"
    root.inputWatts = isNaN(input) ? -1 : input
    root.inputLimitAmps = isNaN(limit) ? -1 : limit
  }

  Timer {
    interval: root.interval
    running: root.running && root.batteryDir !== ""
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!reader.running) reader.running = true
  }
}
