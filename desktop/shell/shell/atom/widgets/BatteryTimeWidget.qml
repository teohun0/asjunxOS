import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS widget: how long the battery lasts at this rate, or until it is full.
WidgetCard {
  id: w
  property var stats: null
  title: Commons.I18n.t("widgets.batteryTime")
  glyph: "schedule"
  tab: "energy"
  function duration(s) {
    var m = Math.max(1, Math.round(s / 60))
    return m < 60 ? Commons.I18n.t("atom.minutes").replace("%1", m)
      : Commons.I18n.t("atom.hoursMinutes").replace("%1", Math.floor(m / 60)).replace("%2", m % 60)
  }
  readonly property real seconds: !stats ? 0 : stats.charging ? stats.secondsToFull : stats.secondsLeft
  Column {
    spacing: Style.space(6)
    Text {
      width: w.width - Style.space(28)
      wrapMode: Text.Wrap
      text: w.stats && w.stats.full ? Commons.I18n.t("battery.full") : w.seconds > 0 ? w.duration(w.seconds) : "–"
      font.family: Style.font.family; font.pixelSize: Style.space(30); font.weight: Font.Bold
      color: Commons.Color.foreground
    }
    Text {
      text: w.stats && w.stats.charging ? Commons.I18n.t("widgets.untilFull") : Commons.I18n.t("widgets.remaining")
      font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
      color: Commons.Color.foreground; opacity: 0.7
    }
  }
}
