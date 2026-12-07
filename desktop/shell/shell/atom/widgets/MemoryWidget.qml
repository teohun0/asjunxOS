import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS widget: memory in use, of all there is.
WidgetCard {
  id: w
  property var stats: null
  title: Commons.I18n.t("widgets.memory")
  glyph: "memory_alt"
  tab: "memory"
  readonly property real share: stats && stats.memTotal > 0 ? stats.memUsed / stats.memTotal : 0
  Column {
    spacing: Style.space(8)
    Text {
      text: w.stats && w.stats.memTotal > 0 ? w.stats.memUsed.toFixed(1) + " GB" : "–"
      font.family: Style.font.family; font.pixelSize: Style.space(36); font.weight: Font.Bold
      color: Commons.Color.foreground
    }
    Rectangle {
      width: w.width - Style.space(28); height: Style.space(18)
      color: "transparent"; border.width: 3; border.color: Commons.Color.foreground
      Rectangle { x: 4; y: 4; height: parent.height - 8; width: (parent.width - 8) * w.share; color: Commons.Color.accent }
    }
    Text {
      text: w.stats && w.stats.memTotal > 0 ? Commons.I18n.t("widgets.ofTotal").replace("%1", Math.round(w.stats.memTotal) + " GB") : ""
      font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
      color: Commons.Color.foreground; opacity: 0.7
    }
  }
}
