import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// atomOS: CryoPreserve's screen. While the battery is almost empty
// (/usr/libexec/atomos-cryo: 5 % or less, until it is above 10 %) the whole
// screen is this: a snowflake above "Charge this iPad above 10% to disable
// CryoPreserve mode" and the charge, on black at the panel's lowest
// brightness. It takes every touch and key, so nothing behind it can be
// used; the apps behind it are paused meanwhile. atomos-cryo shows and hides
// it (`omarchy-shell atom.cryo show LEVEL`, `... hide`); a shell started
// again during CryoPreserve finds its marker and shows it at once. The lock
// screen still comes above it, as it does above everything.
Scope {
  id: root

  property bool on: false
  property int level: -1
  readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/atomos/cryo"

  ShellIpc {
    target: "atom.cryo"
    function show(level: string): void {
      var v = parseInt(level)
      root.level = isNaN(v) ? -1 : v
      root.on = true
    }
    function hide(): void { root.on = false }
    function state(): string { return root.on ? "on" : "off" }
  }

  // A shell started during CryoPreserve (an update, a restart) shows it too.
  Process {
    running: true
    command: ["sh", "-c", "[ -e \"$1\" ] && echo on || echo off", "atomos-cryo", root.marker]
    stdout: StdioCollector { onStreamFinished: if (String(text).trim() === "on") root.on = true }
  }

  Variants {
    model: root.on ? Quickshell.screens : []
    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { left: true; right: true; top: true; bottom: true }
      exclusionMode: ExclusionMode.Ignore
      color: "black"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-cryo"
      // Every key comes here, and goes nowhere.
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      // Every touch comes here, and goes nowhere.
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        preventStealing: true
        onWheel: function(wheel) { wheel.accepted = true }
      }
      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) { event.accepted = true }
      }

      Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(80), Style.space(620))
        spacing: Style.space(22)

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "ac_unit"
          font.family: "Material Symbols Rounded"
          font.pixelSize: Style.space(120)
          color: "#c8e6ff"
        }
        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
          text: Commons.I18n.t("cryo.charge")
          color: "#e6eef5"
          font.family: Style.font.family
          font.pixelSize: Style.font.title + 4
          font.weight: Font.DemiBold
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: root.level >= 0
          text: Commons.I18n.t("cryo.level").replace("%1", root.level)
          color: "#8fa3b5"
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }
      }
    }
  }
}
