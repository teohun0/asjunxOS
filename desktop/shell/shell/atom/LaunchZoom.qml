import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// atomOS: an app opening pops up from its icon, as on an iPad. A card in the
// theme's background with the app's icon grows from where the icon was
// tapped (the dock or the App Library; the middle of the screen otherwise)
// to the whole screen, then fades once the app's window is there (or after
// a moment, for an app that takes longer). It never takes a touch: the card
// lets every input through. With reduced motion (Settings › Appearance ›
// Animations off) nothing plays. Within the playbook's limits: under 300 ms
// to grow, eased out, ending on the app.
Scope {
  id: root

  property var appLibrary: null

  property string icon: ""
  property string appId: ""
  property real originX: -1
  property real originY: -1
  property bool playing: false
  property int knownWindows: 0

  readonly property int growMs: Style.duration(260)
  readonly property int fadeMs: Style.duration(160)

  function play(desktopId, iconName, origin) {
    if (growMs <= 0) return
    root.appId = String(desktopId || "")
    root.icon = root.appLibrary ? root.appLibrary.iconSource(iconName) : Quickshell.iconPath(String(iconName || ""), true)
    root.originX = origin && origin.x !== undefined ? origin.x : -1
    root.originY = origin && origin.y !== undefined ? origin.y : -1
    root.knownWindows = ToplevelManager.toplevels.values.length
    // A launch while one still plays starts it again, from its own icon.
    if (root.playing) {
      root.playing = false
      Qt.callLater(function() { root.playing = true })
    } else {
      root.playing = true
    }
  }

  // The app's window is there: a new window since the launch.
  readonly property bool appShown: playing && ToplevelManager.toplevels.values.length > knownWindows

  Connections {
    target: root.appLibrary
    ignoreUnknownSignals: true
    function onLaunched(desktopId, iconName, origin) { root.play(desktopId, iconName, origin) }
  }

  Variants {
    model: root.playing && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
    PanelWindow {
      id: window
      required property var modelData
      screen: modelData
      anchors { left: true; right: true; top: true; bottom: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "atom-launch"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      // Every touch goes through to what is under it.
      mask: Region {}

      readonly property real startSize: Style.space(64)
      readonly property real fromX: (root.originX >= 0 ? root.originX : width / 2) - startSize / 2
      readonly property real fromY: (root.originY >= 0 ? root.originY : height / 2) - startSize / 2

      Rectangle {
        id: card
        color: Commons.Color.background
        border.width: 3
        border.color: Commons.Color.foreground
        radius: Style.space(16) * (1 - grow.progress) + Style.space(4) * grow.progress
        x: window.fromX * (1 - grow.progress)
        y: window.fromY * (1 - grow.progress)
        width: window.startSize + (window.width - window.startSize) * grow.progress
        height: window.startSize + (window.height - window.startSize) * grow.progress
        opacity: 1

        Image {
          anchors.centerIn: parent
          width: Style.space(64) + Style.space(32) * grow.progress
          height: width
          sourceSize: Qt.size(Style.space(128), Style.space(128))
          source: root.icon
          fillMode: Image.PreserveAspectFit
          smooth: true
          asynchronous: false
        }

        QtObject {
          id: grow
          property real progress: 0
        }

        SequentialAnimation {
          id: sequence
          running: root.playing
          NumberAnimation { target: grow; property: "progress"; from: 0; to: 1; duration: root.growMs; easing.type: Easing.OutCubic }
          // Held until the app's window is there, a little over a second at most.
          ScriptAction { script: holdTimer.restart() }
          PauseAnimation { duration: 0 }
        }
        Timer {
          id: holdTimer
          interval: 1200
          onTriggered: fade.start()
        }
        Connections {
          target: root
          function onAppShownChanged() { if (root.appShown && !sequence.running) fade.start() }
        }
        Connections {
          target: sequence
          function onFinished() { if (root.appShown) fade.start() }
        }
        NumberAnimation {
          id: fade
          target: card
          property: "opacity"
          to: 0
          duration: root.fadeMs
          easing.type: Easing.InOutQuad
          onFinished: { holdTimer.stop(); root.playing = false }
        }
      }
    }
  }
}
