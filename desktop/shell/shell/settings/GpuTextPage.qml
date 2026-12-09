import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Developers ONLY!! › Text on the GPU. Since the desktop
// draws on the A10X's GPU, lines showed beside letters, most of all in
// atomOS Setup: glyphs are uploaded into a texture a few at a time, and the
// PowerVR driver garbles some of those small uploads. Two ways around it, on
// by default on a PowerVR GPU desktop, read by the session as it starts
// (desktop/configuration/login-session, ~/.config/atomos/gpu.conf):
//
//   sharp_shell = true   the shell's text as the software desktop drew it,
//                        whole glyphs, not distance fields stretched on the
//                        GPU (QML_DISABLE_DISTANCEFIELD)
//   cpu_apps = true      GTK 4 apps (Setup, App Store, Files) draw their
//                        windows on the processor, as before the GPU; the
//                        compositor and the web pages stay on the GPU
//
// Either off is for trying the GPU's own text on a newer driver.
Item {
  id: page

  property var settings: null

  width: parent ? parent.width : 0
  height: column.height

  readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/gpu.conf"
  property bool sharpShell: true
  property bool cpuApps: true
  readonly property bool gpuDesktop: Quickshell.env("QT_QUICK_BACKEND") !== "software"
  property bool changed: false

  FileView {
    path: page.path
    printErrors: false
    onLoaded: {
      var lines = String(text()).split("\n")
      for (var i = 0; i < lines.length; i++) {
        var m = /^\s*([a-z_]+)\s*=\s*(\S+)/.exec(lines[i])
        if (!m) continue
        if (m[1] === "sharp_shell") page.sharpShell = m[2] !== "false"
        if (m[1] === "cpu_apps") page.cpuApps = m[2] !== "false"
      }
    }
  }
  function save() {
    page.changed = true
    var text = "# atomOS: text on the GPU (Settings › Developers ONLY!!), read at the next start.\n"
      + "sharp_shell = " + page.sharpShell + "\ncpu_apps = " + page.cpuApps + "\n"
    writer.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1.tmp\" && mv \"$1.tmp\" \"$1\"",
                      "atomos-gpu-text", page.path, text]
    writer.running = true
  }
  Process { id: writer }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    SettingsBox {
      settings: page.settings
      width: parent.width
      SettingsItem {
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.gpuSharpShell")
        detail: Commons.I18n.t("settings.gpuSharpShellDetail")
        isSwitch: true
        switchOn: page.sharpShell
        onActivated: { page.sharpShell = !page.sharpShell; page.save() }
      }
      SettingsItem {
        settings: page.settings
        label: Commons.I18n.t("settings.gpuCpuApps")
        detail: Commons.I18n.t("settings.gpuCpuAppsDetail")
        isSwitch: true
        switchOn: page.cpuApps
        onActivated: { page.cpuApps = !page.cpuApps; page.save() }
      }
    }

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: Commons.I18n.t(page.changed ? "settings.gpuNextStart" : (page.gpuDesktop ? "settings.gpuTextInfo" : "settings.gpuSoftware"))
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      lineHeight: 1.15
    }
  }
}
