import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// atomOS: the top bar's left corner. A grid icon with its name beside it, so
// it says what it opens: the App Library (`omarchy-shell omarchy.dock apps`).
// Held, it opens a terminal, as Omarchy's logo does with the right button.
BarWidget {
  id: root
  moduleName: "atom.applibrary"

  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground
  implicitHeight: barSize
  implicitWidth: content.implicitWidth + Style.space(20)

  Rectangle {
    anchors.fill: parent
    anchors.topMargin: Style.space(5)
    anchors.bottomMargin: Style.space(5)
    radius: height / 2
    color: Util.alpha(root.fg, area.pressed ? 0.16 : 0.08)
  }

  Row {
    id: content
    anchors.centerIn: parent
    spacing: Style.space(6)
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "apps"
      font.family: "Material Symbols Rounded"
      font.pixelSize: Math.round(root.barSize * 0.5)
      color: root.fg
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "App Library"
      font.family: Style.font.family
      font.pixelSize: Style.font.title
      font.weight: Font.Medium
      color: root.fg
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    pressAndHoldInterval: 600
    onClicked: if (root.bar) root.bar.run("omarchy-shell omarchy.dock apps")
    onPressAndHold: if (root.bar) root.bar.run("uwsm-app -- foot")
  }
}
