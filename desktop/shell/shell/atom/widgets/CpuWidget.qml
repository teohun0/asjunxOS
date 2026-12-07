import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS widget: how busy the CPU is, with the last minute as bars.
WidgetCard {
  id: w
  property var stats: null
  title: Commons.I18n.t("widgets.cpu")
  glyph: "memory"
  tab: "cpu"
  readonly property real value: stats ? stats.cpu : -1
  Text {
    text: w.value < 0 ? "–" : Math.round(w.value) + "%"
    font.family: Style.font.family; font.pixelSize: Style.space(40); font.weight: Font.Bold
    color: Commons.Color.foreground
  }
  Spark {
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    width: w.size === "medium" ? parent.width * 0.6 : parent.width
    height: parent.height * (w.size === "medium" ? 0.85 : 0.4)
    values: w.stats ? w.stats.cpuHistory : []
  }
}
