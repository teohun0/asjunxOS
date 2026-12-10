import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import ".." as Atom

// atomOS: what the system widgets show, sampled once for every widget on a
// surface (the home screen, the notification center): processor, GPU and
// memory use with the last minute of each, free storage, and the battery
// (level, state, time left or to full, the power coming in). Only while
// `running`: a surface out of sight samples nothing.
//
// /proc is read by a short process each time (ProcSample.qml), not a
// FileView: /proc's files say they are empty (size 0), and a FileView that
// reads a file's said size got nothing from them, so the processor and
// memory widgets stayed at "–" (atomOS 1.1.0).
Item {
  id: root

  property bool running: true
  property int interval: 3000
  readonly property int history: 20

  property real cpu: -1
  property var cpuHistory: []
  readonly property real gpu: gpuLoad.load
  property var gpuHistory: []
  readonly property bool hasGpu: gpuLoad.kind !== ""
  property real memUsed: 0
  property real memTotal: 0
  property real diskFree: -1
  property real diskTotal: -1
  property var lastCpu: null

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isPresent
  readonly property int level: power.level
  readonly property bool charging: power.charging
  readonly property bool full: power.state === "Full"
  readonly property real secondsLeft: hasBattery && !charging ? (battery.timeToEmpty || 0) : 0
  readonly property real secondsToFull: hasBattery && charging ? (battery.timeToFull || 0) : 0
  readonly property real inputWatts: power.inputWatts
  readonly property real batteryWatts: power.batteryWatts

  Atom.GpuLoad { id: gpuLoad; running: root.running; interval: root.interval }
  Atom.PowerInput { id: power; running: root.running; interval: Math.max(5000, root.interval) }
  Atom.ProcSample {
    id: proc
    onSampled: function(cpuLine, memTotalKb, memAvailableKb) { root.take(cpuLine, memTotalKb, memAvailableKb) }
  }
  Process {
    id: disk
    command: ["df", "-B1", "--output=avail,size", "/"]
    stdout: StdioCollector {
      onStreamFinished: {
        var row = String(text).trim().split("\n")[1]
        var p = row ? row.trim().split(/\s+/) : []
        if (p.length === 2) { root.diskFree = Number(p[0]); root.diskTotal = Number(p[1]) }
      }
    }
  }

  function push(list, value) { var out = list.concat([value]); return out.length > root.history ? out.slice(out.length - root.history) : out }
  function sample() {
    proc.sample()
    if (root.gpu >= 0) root.gpuHistory = root.push(root.gpuHistory, root.gpu)
  }
  function take(cpuLine, memTotalKb, memAvailableKb) {
    var line = String(cpuLine || "").trim().split(/\s+/).slice(1).map(Number)
    if (line.length >= 4) {
      var idle = line[3] + (line[4] || 0), total = 0
      for (var i = 0; i < line.length; i++) total += line[i]
      if (root.lastCpu && total > root.lastCpu.total) {
        root.cpu = Math.max(0, Math.min(100, 100 * (1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total))))
        root.cpuHistory = root.push(root.cpuHistory, root.cpu)
      }
      root.lastCpu = { idle: idle, total: total }
    }
    if (memTotalKb > 0 && memAvailableKb >= 0) { root.memTotal = memTotalKb / 1048576; root.memUsed = (memTotalKb - memAvailableKb) / 1048576 }
  }
  Timer { interval: root.interval; running: root.running; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }
  Timer { interval: 60000; running: root.running; repeat: true; triggeredOnStart: true; onTriggered: if (!disk.running) disk.running = true }
}
