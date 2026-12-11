import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// atomOS 1.1.4: Light and Dark cross-fade, for everything on screen, apps
// included. Before omarchy-theme-set switches, `fade hold` covers the screen
// with a still of itself (a screen copy), so the shell, the windows and the
// wallpaper change their colours underneath unseen; `fade release` then
// fades the still away and the new look shows through it. Touches go through
// to what is below all along. A switch that never says release is let go
// after 8 s; a screen copy that cannot be had means no fade, never a cover.
Item {
  id: root

  property bool opened: false
  property bool releasing: false

  function hold() {
    fadeOut.stop()
    still.opacity = 0
    releasing = false
    opened = true
    safety.restart()
  }
  function release() {
    if (!opened || releasing) return
    safety.stop()
    if (!still.hasContent || still.opacity < 1) { opened = false; return }
    releasing = true
    fadeOut.restart()
  }

  ShellIpc {
    target: "fade"
    function hold(): string { root.hold(); return "ok" }
    // The still is up: the switch may begin.
    function ready(): bool { return root.opened && still.hasContent && still.opacity >= 1 }
    function release(): string { root.release(); return "ok" }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-fade"
    mask: Region {}

    // Taken once, as the window maps; shown only once it has the picture.
    ScreencopyView {
      id: still
      anchors.fill: parent
      captureSource: root.opened ? panel.screen : null
      live: false
      opacity: 0
      onHasContentChanged: if (hasContent && root.opened && !root.releasing) opacity = 1
    }
  }

  Timer { id: safety; interval: 8000; onTriggered: root.release() }

  SequentialAnimation {
    id: fadeOut
    // The apps' first frames in the new colours, then the fade.
    PauseAnimation { duration: 200 }
    NumberAnimation { target: still; property: "opacity"; to: 0; duration: Style.duration(280); easing.type: Easing.InOutQuad }
    ScriptAction { script: { root.opened = false; root.releasing = false } }
  }
}
