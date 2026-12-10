import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Developers ONLY!! › Rendering. What draws each part of
// atomOS, the GPU or the processor (CPU), read by the session as it starts
// (desktop/configuration/login-session, ~/.config/atomos/gpu.conf):
//
//   desktop = gpu | cpu   cpu: the software desktop (Labwc on pixman, Qt's
//                         software renderer), as a board without a GPU driver
//                         runs; then everything below is on the processor too
//   web = gpu | cpu       the Browser (Firefox: software WebRender), the web
//                         apps and the website wallpaper (WebKit: Skia on the
//                         CPU); cpu by default on the PowerVR desktop, whose
//                         driver garbles small glyph uploads into broken text
//   apps = gpu | cpu      GTK 4 apps' own windows (GSK_RENDERER=cairo); cpu by
//                         default on the PowerVR desktop, for the same reason
//   sharp_shell = true    the shell's text from whole glyphs, not distance
//                         fields stretched on the GPU (QML_DISABLE_DISTANCEFIELD)
//
// atomOS 1.1.0 to 1.1.2 had the last two alone ("Text on the GPU"; apps was
// cpu_apps = true/false, still read). Without a choice saved, the page shows
// what the running session uses.
Item {
  id: page

  property var settings: null

  width: parent ? parent.width : 0
  height: column.height

  readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/gpu.conf"
  // What runs now (login-session's exports).
  readonly property bool gpuDesktop: Quickshell.env("QT_QUICK_BACKEND") !== "software" && Quickshell.env("LIBGL_ALWAYS_SOFTWARE") !== "1"
  readonly property string webNow: Quickshell.env("ATOMOS_WEB_RENDERER") === "cpu" || !gpuDesktop ? "cpu" : "gpu"
  readonly property string appsNow: !gpuDesktop || (!!Quickshell.env("ATOMOS_GPU_GSK_RENDERER") && Quickshell.env("GSK_RENDERER") === "cairo") ? "cpu" : "gpu"

  property string desktop: gpuDesktop ? "gpu" : "cpu"
  property string web: webNow
  property string apps: appsNow
  property bool sharpShell: Quickshell.env("QML_DISABLE_DISTANCEFIELD") === "1" || !gpuDesktop
  property bool changed: false

  FileView {
    path: page.path
    printErrors: false
    onLoaded: {
      var lines = String(text()).split("\n")
      for (var i = 0; i < lines.length; i++) {
        var m = /^\s*([a-z_]+)\s*=\s*(\S+)/.exec(lines[i])
        if (!m) continue
        if (m[1] === "desktop" && (m[2] === "gpu" || m[2] === "cpu")) page.desktop = m[2]
        if (m[1] === "web" && (m[2] === "gpu" || m[2] === "cpu")) page.web = m[2]
        if (m[1] === "apps" && (m[2] === "gpu" || m[2] === "cpu")) page.apps = m[2]
        if (m[1] === "cpu_apps") page.apps = m[2] === "false" ? "gpu" : "cpu"
        if (m[1] === "sharp_shell") page.sharpShell = m[2] !== "false"
      }
    }
  }
  function save() {
    page.changed = true
    var text = "# atomOS: what draws each part (Settings › Developers ONLY!! › Rendering), read at the next start.\n"
      + "desktop = " + page.desktop + "\nweb = " + page.web + "\napps = " + page.apps
      + "\nsharp_shell = " + page.sharpShell + "\n"
    writer.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1.tmp\" && mv \"$1.tmp\" \"$1\"",
                      "atomos-rendering", page.path, text]
    writer.running = true
  }
  Process { id: writer }

  // One part's choice: GPU or the processor.
  component Choice: SettingsBox {
    id: choice
    property string value: "gpu"
    property string cpuDetail: Commons.I18n.t("settings.renderCpuDetail")
    property bool usable: true
    signal chosen(string value)
    settings: page.settings
    width: parent.width
    SettingsItem {
      settings: page.settings
      first: true
      label: Commons.I18n.t("settings.renderGpu")
      detail: Commons.I18n.t("settings.renderGpuDetail")
      checked: choice.value === "gpu"
      usable: choice.usable
      onActivated: choice.chosen("gpu")
    }
    SettingsItem {
      settings: page.settings
      label: Commons.I18n.t("settings.renderCpu")
      detail: choice.cpuDetail
      checked: choice.value === "cpu"
      usable: choice.usable
      onActivated: choice.chosen("cpu")
    }
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: Commons.I18n.t(page.changed ? "settings.gpuNextStart" : (page.gpuDesktop ? "settings.renderIntro" : "settings.renderSoftwareNow"))
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      lineHeight: 1.15
    }

    Choice {
      title: Commons.I18n.t("settings.renderDesktop")
      value: page.desktop
      cpuDetail: Commons.I18n.t("settings.renderDesktopCpuDetail")
      onChosen: function(value) { page.desktop = value; page.save() }
    }
    Choice {
      title: Commons.I18n.t("settings.renderWeb")
      value: page.desktop === "cpu" ? "cpu" : page.web
      usable: page.desktop === "gpu"
      onChosen: function(value) { page.web = value; page.save() }
    }
    Choice {
      title: Commons.I18n.t("settings.renderApps")
      value: page.desktop === "cpu" ? "cpu" : page.apps
      usable: page.desktop === "gpu"
      onChosen: function(value) { page.apps = value; page.save() }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.renderShellText")
      SettingsItem {
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.gpuSharpShell")
        detail: Commons.I18n.t("settings.gpuSharpShellDetail")
        isSwitch: true
        switchOn: page.desktop === "cpu" || page.sharpShell
        usable: page.desktop === "gpu"
        onActivated: { page.sharpShell = !page.sharpShell; page.save() }
      }
    }

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      visible: page.desktop === "cpu"
      text: Commons.I18n.t("settings.renderCpuDesktop")
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      lineHeight: 1.15
    }
  }
}
