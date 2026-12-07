import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Software Update, as on an iPad: the system's card (the
// installed atomOS, or the update when there is one, with what it says about
// itself), then where the update stands, a bar for the download and the
// install, and one button. Nothing opens a terminal: the install is
// atomos-update.service's (as root, started through pkexec, so the password
// window says why it asks), and this follows /run/atomos-update/status.json.
// The session puts an installed update to use by itself (atom/Updates.qml).
Item {
  id: page

  property var settings: null
  function t(key) { return Commons.I18n.t(key) }

  width: parent ? parent.width : 0
  height: column.height

  // ------------------------------------------------------------- the data

  property var status: ({})
  readonly property string state: status.state || ""
  readonly property bool busy: ["checking", "preparing", "downloading", "installing", "finishing"].indexOf(state) >= 0
  readonly property bool working: ["preparing", "downloading", "installing", "finishing"].indexOf(state) >= 0
  FileView {
    path: "/run/atomos-update/status.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { page.status = JSON.parse(text()) } catch (e) {} }
    onLoadFailed: page.status = ({})
  }

  // The installed system's element, and the version of its package.
  property var installedElement: ({})
  FileView {
    path: "/usr/share/atomos/about.json"
    printErrors: false
    onLoaded: { try { page.installedElement = JSON.parse(text()) } catch (e) {} }
  }
  property string installedVersion: ""
  Process {
    id: versionRead
    running: true
    command: ["pacman", "-Q", "omarchy-a"]
    stdout: StdioCollector { onStreamFinished: page.installedVersion = String(text).trim().split(/\s+/)[1] || "" }
  }
  // Read again once an update is in use.
  property string appliedId: ""
  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/atomos/update-applied"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { page.appliedId = String(text()).trim(); versionRead.running = true }
  }

  // The battery, as the update itself reads it (it refuses at 30 % or less).
  property int battery: -1
  property string batteryDir: ""
  Process {
    running: true
    command: ["sh", "-c", "for d in /sys/class/power_supply/*; do [ \"$(cat \"$d/type\" 2>/dev/null)\" = Battery ] && { echo \"$d\"; exit; }; done"]
    stdout: SplitParser { onRead: function(line) { if (!page.batteryDir) page.batteryDir = String(line).trim() } }
  }
  FileView {
    id: capacity
    path: page.batteryDir ? page.batteryDir + "/capacity" : ""
    printErrors: false
    onLoaded: { var v = parseInt(String(text()).trim()); page.battery = isNaN(v) ? -1 : v }
  }
  Timer { interval: 30000; repeat: true; running: page.batteryDir !== ""; onTriggered: capacity.reload() }
  readonly property bool batteryLow: battery >= 0 && battery <= 30

  // A look when Settings opens, unless one is recent.
  Component.onCompleted: {
    var age = Date.now() / 1000 - (page.status.checked || 0)
    if (!page.busy && page.state !== "installed" && age > 600) page.check()
  }

  function check() {
    Quickshell.execDetached(["systemctl", "start", "--no-block", "atomos-update-check.service"])
    page.status = Object.assign({}, page.status, { state: "checking" })
  }
  function install() {
    if (page.batteryLow) return
    Quickshell.execDetached(["pkexec", "/usr/libexec/atomos-update-start"])
  }

  // ------------------------------------------------------------- the words

  function size(bytes) {
    bytes = Number(bytes) || 0
    if (bytes >= 1e9) return (bytes / 1e9).toFixed(1) + " GB"
    if (bytes >= 1e6) return (bytes / 1e6).toFixed(1) + " MB"
    return Math.max(1, Math.round(bytes / 1e3)) + " KB"
  }
  function when(seconds) {
    if (!seconds) return ""
    var d = new Date(seconds * 1000)
    var locale = Qt.locale(Commons.I18n.formatLocale)
    var time = locale.toString(d, Commons.TimeFormat.time)
    return d.toDateString() === new Date().toDateString() ? page.t("update.checkedToday").replace("%1", time)
      : page.t("update.checkedOn").replace("%1", locale.toString(d, "d/M/yy")).replace("%2", time)
  }

  // An update shows what it says about itself; otherwise the installed system.
  readonly property bool offered: state === "available" || working || state === "battery" || (state === "failed" && !!status.version && status.version !== status.installed)
  readonly property var element: offered && status.notes && status.notes.name ? status.notes : installedElement
  readonly property string version: card.pretty(offered && status.version ? status.version : installedVersion)

  readonly property string headline: {
    switch (page.state) {
    case "checking": return page.t("update.checking")
    case "available": return page.t("update.available").replace("%1", page.size(status.download))
    case "preparing": return page.t("update.preparing")
    case "downloading": return page.t("update.downloading").replace("%1", page.size(status.downloaded)).replace("%2", page.size(status.download))
    case "installing": return page.t("update.installing").replace("%1", status.step || 0).replace("%2", status.steps || 0)
    case "finishing": return page.t("update.finishing")
    case "installed": return String(status.id) === page.appliedId ? page.t("update.inUse") : page.t("update.applying")
    case "battery": return page.t("update.battery")
    case "offline": return page.t("update.offline")
    case "failed": return page.t("update.failed")
    default: return page.t("update.current")
    }
  }
  readonly property string detail: {
    if (page.state === "failed" || page.state === "offline") return status.message || ""
    if ((page.state === "available" || page.state === "battery") && page.batteryLow)
      return page.t("update.batteryDetail").replace("%1", page.battery)
    if (page.state === "installed" && status.nextStart && status.nextStart.length)
      return page.t("update.nextStart")
    if (!page.busy) return page.when(status.checked)
    return ""
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(16)

    OsCard {
      id: card
      settings: page.settings
      width: parent.width
      element: page.element
      version: page.version
      showProperties: !page.offered
    }

    Rectangle {
      width: parent.width
      height: statusColumn.height + Style.space(36)
      color: page.settings ? page.settings.fill : "transparent"
      border.width: 1
      border.color: page.settings ? page.settings.line : "gray"

      Column {
        id: statusColumn
        x: Style.space(18); y: Style.space(18)
        width: parent.width - Style.space(36)
        spacing: Style.space(12)

        Text {
          width: parent.width
          wrapMode: Text.Wrap
          text: page.headline
          color: page.settings ? page.settings.text : "white"
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.weight: Font.DemiBold
        }

        // The download, then the install: one bar, filled as each goes.
        Rectangle {
          id: bar
          visible: page.working
          width: parent.width
          height: Style.space(14)
          color: "transparent"
          border.width: 2
          border.color: page.settings ? page.settings.text : "white"
          readonly property real level: Math.max(0, Math.min(1, Number(page.status.progress) || 0))
          Rectangle {
            x: 2; y: 2
            height: parent.height - 4
            width: (parent.width - 4) * bar.level
            color: page.settings ? page.settings.accent : "white"
            Behavior on width { NumberAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
          }
          // Getting ready and finishing have no amount: a block that goes to and fro.
          Rectangle {
            id: sweep
            visible: page.state === "preparing" || page.state === "finishing"
            y: 2
            height: parent.height - 4
            width: (parent.width - 4) * 0.25
            color: page.settings ? page.settings.accent : "white"
            SequentialAnimation on x {
              running: sweep.visible
              loops: Animation.Infinite
              NumberAnimation { from: 2; to: bar.width - sweep.width - 2; duration: 900; easing.type: Easing.InOutQuad }
              NumberAnimation { from: bar.width - sweep.width - 2; to: 2; duration: 900; easing.type: Easing.InOutQuad }
            }
          }
        }

        Text {
          width: parent.width
          visible: text !== ""
          wrapMode: Text.Wrap
          text: page.detail
          color: page.settings ? page.settings.dim : "gray"
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        // One button: what can be done now.
        Rectangle {
          id: button
          readonly property string action: page.busy || page.state === "installed" ? ""
            : (page.state === "available" || page.state === "battery" || (page.state === "failed" && page.offered)) ? "install"
            : "check"
          readonly property bool usable: action === "check" || (action === "install" && !page.batteryLow)
          visible: action !== ""
          width: buttonText.implicitWidth + Style.space(40)
          height: Style.space(44)
          color: action === "install" && usable ? (page.settings ? page.settings.accent : "white") : "transparent"
          border.width: 2
          border.color: page.settings ? page.settings.text : "white"
          opacity: usable ? 1 : 0.45
          Text {
            id: buttonText
            anchors.centerIn: parent
            text: button.action === "install" ? page.t(page.state === "failed" ? "update.tryAgain" : "update.install") : page.t("update.checkNow")
            color: button.action === "install" && button.usable ? Commons.Color.background : (page.settings ? page.settings.text : "white")
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.weight: Font.DemiBold
          }
          TapHandler {
            enabled: button.usable
            onTapped: button.action === "install" ? page.install() : page.check()
          }
        }
      }
    }
  }
}
