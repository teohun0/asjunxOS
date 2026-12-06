import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// atomOS: processor and memory use and the battery, in words a glance can
// read: "CPU 12%  ·  RAM 1.4 of 4 GB  ·  86%". Read from /proc and sysfs
// every few seconds; nothing runs while the screen is off, as the shell
// itself is stopped then.
BarWidget {
  id: root
  moduleName: "atom.stats"

  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  property real cpu: -1
  property real memUsed: 0
  property real memTotal: 0
  property int battery: -1
  property bool charging: false
  property var lastCpu: null

  implicitHeight: barSize
  implicitWidth: vertical ? 0 : row.implicitWidth + Style.space(12)
  visible: !vertical

  FileView { id: stat; path: "/proc/stat"; printErrors: false }
  FileView { id: meminfo; path: "/proc/meminfo"; printErrors: false }
  // The first power supply that calls itself a battery, whatever its name.
  property string batteryDir: ""
  Process {
    running: true
    command: ["sh", "-c", "for d in /sys/class/power_supply/*; do [ \"$(cat \"$d/type\" 2>/dev/null)\" = Battery ] && { echo \"$d\"; exit; }; done"]
    stdout: SplitParser { onRead: function(line) { if (!root.batteryDir) root.batteryDir = String(line).trim() } }
  }
  FileView { id: capacity; path: root.batteryDir ? root.batteryDir + "/capacity" : ""; printErrors: false }
  FileView { id: status; path: root.batteryDir ? root.batteryDir + "/status" : ""; printErrors: false }

  function sample() {
    stat.reload(); meminfo.reload(); capacity.reload(); status.reload()
    var line = String(stat.text() || "").split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
    if (line.length >= 4) {
      var idle = line[3] + (line[4] || 0)
      var total = 0
      for (var i = 0; i < line.length; i++) total += line[i]
      if (root.lastCpu && total > root.lastCpu.total)
        root.cpu = Math.max(0, Math.min(100, 100 * (1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total))))
      root.lastCpu = { idle: idle, total: total }
    }
    var mem = String(meminfo.text() || "")
    var t = /MemTotal:\s+(\d+)/.exec(mem), a = /MemAvailable:\s+(\d+)/.exec(mem)
    if (t && a) { root.memTotal = Number(t[1]) / 1048576; root.memUsed = (Number(t[1]) - Number(a[1])) / 1048576 }
    var c = root.batteryDir ? parseInt(String(capacity.text() || "").trim()) : NaN
    root.battery = isFinite(c) ? c : -1
    root.charging = /Charging|Full/.test(String(status.text() || ""))
  }

  Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(14)

    component Stat: Row {
      property string glyph
      property string value
      spacing: Style.space(4)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.glyph
        font.family: "Material Symbols Rounded"
        font.pixelSize: Math.round(root.barSize * 0.46)
        color: root.fg
        opacity: 0.8
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.value
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.features: { "tnum": 1 }
        color: root.fg
      }
    }

    Stat { glyph: "memory"; value: root.cpu < 0 ? "CPU –" : "CPU " + Math.round(root.cpu) + "%" }
    Stat { glyph: "memory_alt"; value: root.memTotal > 0 ? "RAM " + root.memUsed.toFixed(1) + " of " + Math.round(root.memTotal) + " GB" : "RAM –" }
    Stat {
      visible: root.battery >= 0
      glyph: root.charging ? "battery_charging_full" : (root.battery > 80 ? "battery_full" : root.battery > 50 ? "battery_5_bar" : root.battery > 20 ? "battery_3_bar" : "battery_1_bar")
      value: root.battery + "%"
    }
  }
}
