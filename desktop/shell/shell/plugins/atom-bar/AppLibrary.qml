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
    // Neo-Brutal: a flat yellow key with a hard outline.
    radius: Style.space(6)
    color: area.pressed ? Qt.darker(Commons.Color.accent, 1.15) : Commons.Color.accent
    border.width: 2
    border.color: Commons.Color.foreground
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
      color: "#000000"
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Commons.I18n.t("atom.appLibrary")
      font.family: Style.font.family
      font.pixelSize: Style.font.title
      font.weight: Font.Bold
      color: "#000000"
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
