import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons

// atomOS: plugging the charger in drops a water droplet just under the top
// bar: it falls into a pool that fills to the battery's level, with how full
// it is and when it will be full. It shows for a few seconds and lets every
// tap through. From UPower (the same battery the bar's icon reads).
Scope {
  id: root

  readonly property var device: UPower.displayDevice
  readonly property bool present: !!device && device.isPresent
  readonly property bool charging: present && (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge)
  readonly property bool full: present && device.state === UPowerDeviceState.FullyCharged
  readonly property real level: present ? Math.max(0, Math.min(1, device.percentage > 1 ? device.percentage / 100 : device.percentage)) : 0
  readonly property real secondsToFull: present && device.timeToFull ? device.timeToFull : 0
  property bool showing: false
  property bool wasCharging: false

  function duration(seconds) {
    var minutes = Math.max(1, Math.round(seconds / 60))
    if (minutes < 60) return Commons.I18n.t("atom.minutes").replace("%1", minutes)
    return Commons.I18n.t("atom.hoursMinutes").replace("%1", Math.floor(minutes / 60)).replace("%2", minutes % 60)
  }
  readonly property string detail: full ? Commons.I18n.t("atom.full")
    : secondsToFull > 0 ? Commons.I18n.t("atom.fullIn").replace("%1", duration(secondsToFull)) : ""

  onChargingChanged: {
    if (charging && !wasCharging) { showing = true; hide.restart() }
    wasCharging = charging
  }
  Component.onCompleted: wasCharging = charging

  Timer { id: hide; interval: 6500; onTriggered: root.showing = false }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      visible: root.showing || card.opacity > 0
      anchors { top: true }
      margins.top: Style.bar.sizeHorizontal + Style.space(10)
      implicitWidth: Style.space(360)
      implicitHeight: Style.space(96)
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-charging"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}

      Item {
        id: card
        anchors.fill: parent
        opacity: root.showing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(220) } }
        transform: Translate { y: root.showing ? 0 : -Style.space(16); Behavior on y { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutBack } } }

        // Neo-Brutal slab: hard shadow, hard outline.
        Rectangle { x: Style.space(5); y: Style.space(5); width: parent.width - Style.space(5); height: parent.height - Style.space(5); radius: Style.space(12); color: Commons.Color.foreground }
        Rectangle {
          id: slab
          width: parent.width - Style.space(5); height: parent.height - Style.space(5)
          radius: Style.space(12)
          color: Commons.Color.background
          border.width: 3
          border.color: Commons.Color.foreground

          // The pool the drop falls into, filled to the battery's level.
          Item {
            id: pool
            x: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(52); height: Style.space(60)
            clip: true

            Rectangle {
              anchors.bottom: parent.bottom
              width: parent.width
              height: Style.space(30)
              radius: Style.space(8)
              color: "transparent"
              border.width: 3
              border.color: Commons.Color.foreground
              Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 3
                height: Math.max(2, (parent.height - 6) * root.level)
                radius: Style.space(5)
                color: "#2f80ff"
              }
              // The ripple where the drop lands.
              Rectangle {
                id: ripple
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 3 - Math.max(2, (parent.height - 6) * root.level) - height / 2
                width: Style.space(8); height: Style.space(4)
                radius: height / 2
                color: "transparent"
                border.width: 2
                border.color: Commons.Color.foreground
                opacity: 0
              }
            }

            // The droplet.
            Canvas {
              id: drop
              anchors.horizontalCenter: parent.horizontalCenter
              width: Style.space(18); height: Style.space(24)
              y: -height
              onPaint: {
                var c = getContext("2d")
                c.reset()
                var w = width, h = height, lw = 2.5
                c.beginPath()
                c.moveTo(w / 2, lw)
                c.bezierCurveTo(w / 2, h * 0.28, w - lw, h * 0.48, w - lw, h * 0.66)
                c.arc(w / 2, h * 0.66, w / 2 - lw, 0, Math.PI, false)
                c.bezierCurveTo(lw, h * 0.48, w / 2, h * 0.28, w / 2, lw)
                c.closePath()
                c.fillStyle = "#2f80ff"
                c.fill()
                c.lineWidth = lw
                c.strokeStyle = String(Commons.Color.foreground)
                c.stroke()
              }
            }

            SequentialAnimation {
              running: root.showing
              loops: Animation.Infinite
              ScriptAction { script: { drop.y = -drop.height; drop.opacity = 1; ripple.opacity = 0; ripple.width = Style.space(8) } }
              NumberAnimation { target: drop; property: "y"; to: pool.height - Style.space(30) - drop.height * 0.6; duration: 520; easing.type: Easing.InQuad }
              ParallelAnimation {
                NumberAnimation { target: drop; property: "opacity"; to: 0; duration: 120 }
                NumberAnimation { target: ripple; property: "opacity"; from: 1; to: 0; duration: 520 }
                NumberAnimation { target: ripple; property: "width"; from: Style.space(8); to: Style.space(40); duration: 520; easing.type: Easing.OutCubic }
              }
              PauseAnimation { duration: 260 }
            }
          }

          Column {
            anchors.left: pool.right
            anchors.leftMargin: Style.space(16)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)
            Text {
              text: Commons.I18n.t("atom.charging") + "  " + Math.round(root.level * 100) + "%"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.title + 2
              font.weight: Font.Bold
            }
            Text {
              visible: text !== ""
              width: parent.width
              elide: Text.ElideRight
              text: root.detail
              color: Commons.Color.foreground
              opacity: 0.75
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }
  }

  IpcHandler {
    target: "atom.charging"
    // For trying the animation without a charger: `omarchy-shell atom.charging show`.
    function show(): void { root.showing = true; hide.restart() }
  }
}
