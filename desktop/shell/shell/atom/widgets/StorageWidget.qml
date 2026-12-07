import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS widget: free storage, of all there is.
WidgetCard {
  id: w
  property var stats: null
  title: Commons.I18n.t("widgets.storage")
  glyph: "hard_drive"
  tab: "disk"
  readonly property real used: stats && stats.diskTotal > 0 ? 1 - stats.diskFree / stats.diskTotal : 0
  Column {
    spacing: Style.space(8)
    Text {
      text: w.stats && w.stats.diskFree >= 0 ? Math.round(w.stats.diskFree / 1e9) + " GB" : "–"
      font.family: Style.font.family; font.pixelSize: Style.space(36); font.weight: Font.Bold
      color: Commons.Color.foreground
    }
    Rectangle {
      width: w.width - Style.space(28); height: Style.space(18)
      color: "transparent"; border.width: 3; border.color: Commons.Color.foreground
      Rectangle { x: 4; y: 4; height: parent.height - 8; width: (parent.width - 8) * w.used; color: Commons.Color.accent }
    }
    Text {
      text: Commons.I18n.t("widgets.free")
      font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
      color: Commons.Color.foreground; opacity: 0.7
    }
  }
}
