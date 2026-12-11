import QtQuick
import Quickshell
import Quickshell.Io

// atomOS: how busy the GPU is, in percent (-1 while unknown or without a
// GPU), for the top bar, the widgets and Settings. The best reading the
// driver offers, found once by /usr/libexec/atomos-gpu-source (Performance
// asks it too): gpu_busy_percent, devfreq's load, or the share of time the
// GPU was awake (runtime PM; the A10X's PowerVR sleeps when idle). The GPU is
// the device behind a render node: 1.1.2 took the display's connector for
// it, whose times never move, and showed "–". Read by a short process each
// sample: a FileView reads a file's said size, which sysfs and /proc do not
// always say truly.
Item {
  id: root

  property int interval: 3000
  property bool running: true
  property real load: -1
  property string kind: ""        // "busy", "devfreq" or "runtime"
  property string path: ""
  property var last: null

  // Where the reading is; again every 30 s while there is none yet (a GPU
  // driver that loads after the shell starts), ten times at most.
  property int looks: 0
  function find() { if (!finder.running) { root.looks++; finder.running = true } }
  Process {
    id: finder
    running: true
    command: ["/usr/libexec/atomos-gpu-source"]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = String(line).trim().split(" ")
        if (parts.length === 2 && !root.kind) { root.kind = parts[0]; root.path = parts[1] }
      }
    }
  }
  Timer { interval: 30000; repeat: true; running: root.kind === "" && root.looks < 10; onTriggered: root.find() }
  Process {
    id: reader
    command: root.kind === "runtime"
      ? ["sh", "-c", "cat \"$1/runtime_active_time\" \"$1/runtime_suspended_time\"", "gpu", root.path]
      : ["cat", root.path]
    stdout: StdioCollector { onStreamFinished: root.take(String(text)) }
  }

  function sample() { if (root.kind !== "" && !reader.running) reader.running = true }
  function take(text) {
    var lines = text.trim().split(/\s+/)
    if (root.kind === "busy" || root.kind === "devfreq") {
      var v = parseInt(lines[0] || "")
      root.load = isNaN(v) ? -1 : Math.max(0, Math.min(100, v))
    } else if (root.kind === "runtime") {
      var a = Number(lines[0]), s = Number(lines[1])
      if (lines.length >= 2 && isFinite(a) && isFinite(s)) {
        if (root.last && a + s > root.last.a + root.last.s)
          root.load = Math.max(0, Math.min(100, 100 * (a - root.last.a) / ((a + s) - (root.last.a + root.last.s))))
        root.last = { a: a, s: s }
      }
    }
  }
  Timer { interval: root.interval; running: root.running && root.kind !== ""; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }
}
