import QtQuick
import Quickshell.Io

// atomOS: the processor's and memory's figures from /proc, for the top bar
// and the widgets: one short process a sample reads /proc/stat's first line
// and MemTotal and MemAvailable, and `sampled` hands them over. /proc's
// files say they are empty (size 0), so a FileView, which reads a file's
// said size, got nothing from them; a process reads them to the end.
Item {
  id: root

  signal sampled(string cpuLine, real memTotalKb, real memAvailableKb)

  function sample() { if (!reader.running) reader.running = true }

  Process {
    id: reader
    command: ["sh", "-c", "head -n 1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
    property string collected: ""
    stdout: StdioCollector { onStreamFinished: reader.collected = String(text) }
    onExited: {
      var text = reader.collected
      var cpu = ""
      var lines = text.split("\n")
      for (var i = 0; i < lines.length; i++) if (/^cpu\s/.test(lines[i])) { cpu = lines[i]; break }
      var t = /MemTotal:\s+(\d+)/.exec(text), a = /MemAvailable:\s+(\d+)/.exec(text)
      root.sampled(cpu, t ? Number(t[1]) : -1, a ? Number(a[1]) : -1)
    }
  }
}
