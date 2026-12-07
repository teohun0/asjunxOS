import QtQuick
import qs.Commons
import qs.Commons as Commons

// atomOS widget: the battery's level and state; medium adds the power in and out.
WidgetCard {
  id: w
  property var stats: null
  title: Commons.I18n.t("widgets.battery")
  glyph: stats && stats.charging ? "battery_charging_full" : "battery_full"
  tab: "energy"
  Column {
    spacing: Style.space(6)
    Text {
      text: w.stats && w.stats.level >= 0 ? w.stats.level + "%" : "–"
      font.family: Style.font.family; font.pixelSize: Style.space(40); font.weight: Font.Bold
      color: Commons.Color.foreground
    }
    // The level as a slab.
    Rectangle {
      width: Style.space(120); height: Style.space(18)
      color: "transparent"; border.width: 3; border.color: Commons.Color.foreground
      Rectangle {
        x: 4; y: 4; height: parent.height - 8
        width: (parent.width - 8) * Math.max(0, w.stats ? w.stats.level : 0) / 100
        color: w.stats && w.stats.level >= 0 && w.stats.level <= 20 && !w.stats.charging ? Commons.Color.urgent : Commons.Color.accent
      }
    }
    Text {
      text: !w.stats ? "" : w.stats.full ? Commons.I18n.t("battery.full") : w.stats.charging ? Commons.I18n.t("battery.charging") : Commons.I18n.t("battery.onBattery")
      font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
      color: Commons.Color.foreground; opacity: 0.7
    }
  }
  Column {
    visible: w.size === "medium"
    anchors.right: parent.right
    spacing: Style.space(6)
    Text { text: Commons.I18n.t("battery.powerIn"); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; color: Commons.Color.foreground; opacity: 0.7 }
    Text {
      text: w.stats && w.stats.inputWatts >= 0 ? w.stats.inputWatts.toFixed(1) + " W" : "–"
      font.family: Style.font.family; font.pixelSize: Style.font.title; font.weight: Font.Bold; color: Commons.Color.foreground
    }
    Text { text: w.stats && w.stats.charging ? Commons.I18n.t("battery.intoBattery") : Commons.I18n.t("battery.fromBattery"); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; color: Commons.Color.foreground; opacity: 0.7 }
    Text {
      text: w.stats && w.stats.batteryWatts >= 0 ? w.stats.batteryWatts.toFixed(1) + " W" : "–"
      font.family: Style.font.family; font.pixelSize: Style.font.title; font.weight: Font.Bold; color: Commons.Color.foreground
    }
  }
}
