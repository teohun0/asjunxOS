import QtQuick
import Quickshell
import Quickshell.Io

// atomOS: how busy the GPU is, in percent (-1 while unknown or without a
// GPU), for the top bar, the widgets and Settings. The best reading the
// driver offers, keyed on what it has, not on a board:
//   - gpu_busy_percent (amdgpu and others),
//   - devfreq's load ("37@500000000Hz"),
//   - else the share of time the GPU was powered up since the last sample
//     (runtime PM): a GPU that sleeps when idle, as the A10X's PowerVR does,
//     is awake while it draws, so this follows its work closely.
// The display-only driver (simpledrm) is not the GPU. Read by a short
// process each sample: a FileView reads a file's said size, which sysfs and
// /proc do not always say truly.
Item {
  id: root

  property int interval: 3000
  property bool running: true
  property real load: -1
  property string kind: ""        // "busy", "devfreq" or "runtime"
  property string path: ""
  property var last: null

  Process {
    running: true
    command: ["sh", "-c",
      "for c in /sys/class/drm/card[0-9]*; do d=$(readlink -f \"$c/device\") || continue; drv=$(basename \"$(readlink -f \"$d/driver\")\" 2>/dev/null);" +
      " [ \"$drv\" = simpledrm ] && continue; [ -r \"$d/gpu_busy_percent\" ] && { echo \"busy $d/gpu_busy_percent\"; exit; };" +
      " for f in \"$d\"/devfreq/*/load; do [ -r \"$f\" ] && { echo \"devfreq $f\"; exit; }; done;" +
      " [ -r \"$d/power/runtime_active_time\" ] && { echo \"runtime $d/power\"; exit; }; done"]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = String(line).trim().split(" ")
        if (parts.length === 2 && !root.kind) { root.kind = parts[0]; root.path = parts[1] }
      }
    }
  }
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
