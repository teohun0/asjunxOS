import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// atomOS: the date and the time in the top bar. On its side the tablet has
// room for the whole date ("Monday, 7 December  13:08"); held upright the
// bar is narrower, so the date is the short one of the language's own order
// (7/12/26 in Singapore, 12/7/26 in the US) beside the time.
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

  Text {
    id: label
    anchors.centerIn: parent
    text: root.locale.toString(root.now, root.portrait ? root.shortDate : "dddd, d MMMM")
      + "  " + root.locale.toString(root.now, Commons.TimeFormat.time)
    color: root.fg
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
    font.weight: Font.DemiBold
    font.features: { "tnum": 1 }
  }
}
