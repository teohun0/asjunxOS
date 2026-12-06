import QtQuick
import Quickshell.Io
import qs.Commons

// atomOS: Night Light is the shell's orange filter (atom/NightLight.qml),
// which works on labwc and on the iPad's display; Omarchy's hyprsunset
// needs Hyprland. This service keeps the interface the control center's
// tile, the bar's indicator and the `nightlight` IPC target use.
Item {
  id: root

  // Injected by omarchy-shell (the first-party service loader).
  property var shell: null

  readonly property var light: shell && shell.nightLight ? shell.nightLight : null
  readonly property bool stateLoaded: !!light
  readonly property bool enabled: !!light && light.active
  readonly property var temperature: enabled ? 4000 : 6500

  function refresh() {}
  function setNightlight(value) {
    if (!light) return
    if (value) light.set("enabled", true)
    else { light.set("enabled", false); if (light.schedule && light.inHours) light.set("schedule", false) }
  }
  function toggle() { setNightlight(!enabled) }
  function applyTemperature(temp) { setNightlight(Number(temp) < 6500) }

  ShellIpc {
    target: "nightlight"

    function status(): string {
      return JSON.stringify({ enabled: root.enabled, temperature: root.temperature })
    }
    function refresh(): void {}
    function enable(): string { root.setNightlight(true); return "enabled" }
    function disable(): string { root.setNightlight(false); return "disabled" }
    function toggle(): string {
      var enabling = !root.enabled
      root.setNightlight(enabling)
      return enabling ? "enabled" : "disabled"
    }
  }
}
