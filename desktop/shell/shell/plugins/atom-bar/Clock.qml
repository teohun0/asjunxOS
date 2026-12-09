import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// atomOS: the date and the time in the top bar. On its side the tablet has
// room for the whole date ("Monday, 7 December  13:08"); held upright the
// bar is narrower, so the date is the short one of the language's own order
// (7/12/26 in Singapore, 12/7/26 in the US) beside the time. The short one
// also when the whole date would not fit between the bar's sides (a long
// window title, the iPad's figures and status icons, a larger text size).
BarWidget {
  id: root
  moduleName: "atom.clock"

  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  readonly property var screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  readonly property bool portrait: !!screen && screen.height > screen.width
  property date now: new Date()
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  // The language's short date, its year in two figures and no leading zeros.
  readonly property string shortDate: locale.dateFormat(Locale.ShortFormat)
    .replace(/yyyy/, "yy").replace(/dd/, "d").replace(/MM/, "M")
  readonly property string time: root.locale.toString(root.now, Commons.TimeFormat.time)
  readonly property string longText: root.locale.toString(root.now, "dddd, d MMMM") + "  " + time
  // The room the bar leaves its middle (Bar.qml), -1 while it is not known.
  readonly property real room: bar && bar.centerRoom !== undefined ? bar.centerRoom : -1
  readonly property bool longFits: room < 0 || longMetrics.advanceWidth + Style.space(16) <= room

  implicitHeight: barSize
  implicitWidth: vertical ? 0 : label.implicitWidth + Style.space(16)
  visible: !vertical

  // On the minute.
  Timer {
    interval: 1000 * (60 - root.now.getSeconds()) + 50
    running: true
    repeat: false
    onTriggered: { root.now = new Date(); restart() }
  }

  TextMetrics { id: longMetrics; font: label.font; text: root.longText }

  Text {
    id: label
    anchors.centerIn: parent
    text: root.portrait || !root.longFits
      ? root.locale.toString(root.now, root.shortDate) + "  " + root.time
      : root.longText
    color: root.fg
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.weight: Font.DemiBold
    font.features: { "tnum": 1 }
  }
}
