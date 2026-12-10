import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../../atom" as Atom

// atomOS: processor, GPU and memory use, in figures a glance can read. Held
// upright (portrait) each is its symbol and its number only ("12%"), so the
// bar stays tidy; on its side the name comes too ("CPU 12%"). A tap opens
// Omactivity on that figure's tab (atomos-activity). The battery is the
// power widget's alone. Read from /proc and sysfs every few seconds; nothing
// runs while the screen is off, as the shell itself is stopped then.
BarWidget {
  id: root
  moduleName: "atom.stats"

  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  property real cpu: -1
  property real memUsed: 0
  property real memTotal: 0
  property var lastCpu: null
  readonly property var screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  readonly property bool portrait: !!screen && screen.height > screen.width

  implicitHeight: barSize
  implicitWidth: vertical ? 0 : row.implicitWidth + Style.space(12)
  visible: !vertical

  // /proc read by a short process (atom/ProcSample.qml): a FileView got
  // nothing from /proc's files, which say they are empty.
  Atom.ProcSample {
    id: proc
    onSampled: function(cpuLine, memTotalKb, memAvailableKb) { root.take(cpuLine, memTotalKb, memAvailableKb) }
  }
  Atom.GpuLoad { id: gpu; interval: 3000 }

  function sample() { proc.sample() }
  function take(cpuLine, memTotalKb, memAvailableKb) {
    var line = String(cpuLine || "").trim().split(/\s+/).slice(1).map(Number)
    if (line.length >= 4) {
      var idle = line[3] + (line[4] || 0)
      var total = 0
      for (var i = 0; i < line.length; i++) total += line[i]
      if (root.lastCpu && total > root.lastCpu.total)
        root.cpu = Math.max(0, Math.min(100, 100 * (1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total))))
      root.lastCpu = { idle: idle, total: total }
    }
    if (memTotalKb > 0 && memAvailableKb >= 0) { root.memTotal = memTotalKb / 1048576; root.memUsed = (memTotalKb - memAvailableKb) / 1048576 }
  }

  Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }

  function percent(v) { return v < 0 ? "–" : Math.round(v) + "%" }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(root.portrait ? 10 : 14)

    component Stat: Item {
      id: statItem
      property string glyph
      property string value
      property string tab
      implicitWidth: statRow.implicitWidth
      implicitHeight: root.barSize
      Row {
        id: statRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: statItem.glyph
          font.family: "Material Symbols Rounded"
          font.pixelSize: Math.round(root.barSize * 0.46)
          color: root.fg
          opacity: 0.8
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: statItem.value
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.features: { "tnum": 1 }
          color: root.fg
        }
      }
      TapHandler { onTapped: Quickshell.execDetached(["atomos-activity", statItem.tab]) }
    }

    Stat {
      glyph: "memory"; tab: "cpu"
      value: root.portrait ? root.percent(root.cpu) : Commons.I18n.t("atom.cpu").replace("%1", root.cpu < 0 ? "–" : Math.round(root.cpu))
    }
    Stat {
      visible: gpu.kind !== ""
      glyph: "developer_board"; tab: "gpu"
      value: root.portrait ? root.percent(gpu.load) : Commons.I18n.t("atom.gpu").replace("%1", gpu.load < 0 ? "–" : Math.round(gpu.load))
    }
    Stat {
      glyph: "memory_alt"; tab: "memory"
      value: root.portrait ? (root.memTotal > 0 ? root.memUsed.toFixed(1) + " GB" : "–")
        : Commons.I18n.t("atom.ram").replace("%1", root.memTotal > 0 ? root.memUsed.toFixed(1) : "–").replace("%2", root.memTotal > 0 ? Math.round(root.memTotal) : "–")
    }
  }
}
