import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Software Update, as on an iPad: the system's card (the
// installed atomOS, or the update when there is one, by the name of its
// GitHub release, with what it says about itself), then where the update
// stands: one button that, once tapped, opens into a bar showing how far
// the download and then the install have come and about how long is left
// (atomOS 1.1.4), with a tick once it has downloaded. A low battery does not
// stop the download: the
// downloaded update waits for more than 20 % (10 % while charging) and then
// installs by itself.
// Nothing opens a terminal: the install is atomos-update.service's (as root,
// started through sudo, whose password atomOS's own window asks for, saying
// why: atomos-askpass and plugins/polkit), and this
// follows /run/atomos-update/status.json. A failure is said in a sentence;
// pacman's own words show with Developers ONLY!! › Verbose Errors. The
// session puts an installed update to use by itself (atom/Updates.qml).
Item {
  id: page

  property var settings: null
  function t(key) { return Commons.I18n.t(key) }

  width: parent ? parent.width : 0
  height: column.height

  // ------------------------------------------------------------- the data

  property var status: ({})
  readonly property string state: status.state || ""
  readonly property bool busy: ["checking", "preparing", "downloading", "waiting", "installing", "finishing"].indexOf(state) >= 0
  readonly property bool working: ["preparing", "downloading", "waiting", "installing", "finishing"].indexOf(state) >= 0
  // Downloaded, all of it, and not yet installed: the tick.
  readonly property bool downloaded: !!status.ready && ["waiting", "battery", "available", "preparing", "downloading"].indexOf(state) >= 0
    || ["waiting", "installing", "finishing"].indexOf(state) >= 0

  // Developers ONLY!! › Verbose Errors: pacman's own words under a failure.
  property bool verbose: false
  Process {
    running: true
    command: ["sh", "-c", "[ -e \"$HOME/.local/state/omarchy/toggles/verbose-errors\" ] && echo on || echo off"]
    stdout: StdioCollector { onStreamFinished: page.verbose = String(text).trim() === "on" }
  }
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

  // The battery, as the update itself reads it (it installs above 20 %, or
  // above 10 % while charging; below, a downloaded update waits).
  property int battery: -1
  property bool charging: false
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
  FileView {
    id: chargeState
    path: page.batteryDir ? page.batteryDir + "/status" : ""
    printErrors: false
    onLoaded: { var v = String(text()).trim(); page.charging = v === "Charging" || v === "Full" }
  }
  Timer { interval: 30000; repeat: true; running: page.batteryDir !== ""; onTriggered: { capacity.reload(); chargeState.reload() } }
  readonly property bool batteryLow: battery >= 0 && battery <= (charging ? 10 : 20)

  // A look when Settings opens, unless one is recent.
  Component.onCompleted: {
    var age = Date.now() / 1000 - (page.status.checked || 0)
    if (!page.busy && page.state !== "installed" && age > 600) page.check()
  }

  function check() {
    Quickshell.execDetached(["systemctl", "start", "--no-block", "atomos-update-check.service"])
    page.status = Object.assign({}, page.status, { state: "checking" })
  }
  // atomOS 1.1.4: started through sudo, not pkexec. The password is asked
  // in atomOS's window (atomos-askpass hands sudo what is typed there; the
  // window names the update, os.atomos.update.install). pkexec needed the
  // shell to be registered as polkit's agent at that moment, and when it was
  // not, the tap did nothing at all.
  property bool notStarted: false
  Process {
    id: starter
    command: ["env", "SUDO_ASKPASS=/usr/libexec/atomos-askpass", "ATOMOS_AUTH_COMMAND=os.atomos.update.install",
              "sudo", "-A", "/usr/libexec/atomos-update-start"]
    onExited: function(code) { page.notStarted = code !== 0 }
  }
  function install() {
    if (starter.running) return
    page.notStarted = false
    starter.running = true
  }

  // ------------------------------------------------------------ time left
  //
  // From how fast this part (the download, then the install) has gone since
  // this page first saw it: what it did since then over the time it took.
  // Each new reading sets the end again; between readings it counts down.
  property string etaPhase: ""
  property real etaStart: 0      // ms, when this page first saw the part
  property real etaDone0: 0      // how much was done then (bytes or packages)
  property real etaFinish: 0     // ms, the estimated end; 0 while there is none
  property real etaNow: Date.now()
  function etaFeed() {
    var phase = page.state, done = 0, total = 0
    if (phase === "downloading") { done = Number(status.downloaded) || 0; total = Number(status.download) || 0 }
    else if (phase === "installing") { done = Number(status.step) || 0; total = Number(status.steps) || 0 }
    var now = Date.now()
    if (phase !== page.etaPhase || done < page.etaDone0) {
      page.etaPhase = phase
      page.etaStart = now
      page.etaDone0 = done
      page.etaFinish = 0
      return
    }
    // Three seconds of it at least, or the first burst decides it all.
    if (total <= 0 || done <= page.etaDone0 || now - page.etaStart < 3000) return
    page.etaFinish = now + (total - done) / ((done - page.etaDone0) / (now - page.etaStart))
  }
  onStatusChanged: etaFeed()
  Timer { interval: 1000; repeat: true; running: page.working; onTriggered: page.etaNow = Date.now() }
  readonly property string etaText: {
    if (state !== "downloading" && state !== "installing") return ""
    if (!etaFinish) return page.t("update.etaEstimating")
    var left = Math.max(0, (etaFinish - etaNow) / 1000)
    if (left < 60) return page.t("update.etaLessMinute")
    var minutes = Math.round(left / 60)
    if (minutes < 60) return page.t("update.etaMinutes").replace("%1", minutes)
    return page.t("update.etaHours").replace("%1", Math.floor(minutes / 60)).replace("%2", minutes % 60)
  }
  readonly property real level: Math.max(0, Math.min(1, Number(status.progress) || 0))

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
  // The GitHub release's name, as atomos-update read it: the update's, or
  // the installed system's while it is the one atomos-update last named.
  readonly property string releaseName: offered ? (status.name || "")
    : (installedVersion && status.installed && installedVersion === String(status.installed).split(" ")[0] ? (status.installedName || "") : "")

  readonly property string headline: {
    switch (page.state) {
    case "checking": return page.t("update.checking")
    case "available": return page.t("update.available").replace("%1", page.size(status.download))
    case "preparing": return page.t("update.preparing")
    case "downloading": return page.t("update.downloading").replace("%1", page.size(status.downloaded)).replace("%2", page.size(status.download))
    case "waiting": return page.t("update.waiting")
    case "installing": return page.t("update.installing").replace("%1", status.step || 0).replace("%2", status.steps || 0)
    case "finishing": return page.t("update.finishing")
    case "installed": return String(status.id) === page.appliedId ? page.t("update.inUse") : page.t("update.applying")
    case "battery": return page.t("update.battery")
    case "offline": return page.t("update.offline")
    case "failed": return page.t("update.failed")
    default: return page.t("update.current")
    }
  }
  // A failure in a sentence; pacman's own words with Verbose Errors.
  function reasonText() {
    var code = status.reason || "other"
    var key = "update.reason." + code
    var said = page.t(key)
    return said && said !== key ? said : page.t("update.reason.other")
  }
  readonly property string detail: {
    if (page.state === "failed")
      return page.verbose && status.message ? page.reasonText() + "\n" + status.message : page.reasonText()
    if (page.state === "offline") return page.verbose ? (status.message || "") : page.t("update.reason.network")
    if (page.state === "waiting")
      return page.t("update.waitingDetail").replace("%1", status.battery !== undefined ? status.battery : page.battery)
    if (page.state === "battery")
      return page.t("update.batteryDetail").replace("%1", page.battery >= 0 ? page.battery : (status.battery || 0))
    if (page.state === "available" && page.batteryLow)
      return page.t("update.batteryLowInstall").replace("%1", page.battery)
    if (page.state === "installed" && status.nextStart && status.nextStart.length)
      return page.t("update.nextStart")
    if (page.notStarted && !page.busy) return page.t("update.notStarted")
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
      name: page.releaseName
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

        // Downloaded: a tick, before the install's bar.
        Row {
          visible: page.downloaded
          spacing: Style.space(8)
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "download_done"
            font.family: "Material Symbols Rounded"
            font.pixelSize: Style.font.title + 4
            color: page.settings ? page.settings.accent : "white"
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: page.t("update.downloaded")
            color: page.settings ? page.settings.text : "white"
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.weight: Font.DemiBold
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

        // One control, what can be done now. Idle it is the button; tapped,
        // it opens across the card into the bar (atomOS 1.1.4): filled as the
        // download goes, then again as the install does, with how far in
        // percent at its left and about how long is left at its right.
        // Getting ready and finishing have no amount: a block that goes to
        // and fro. Waiting for the battery, the download's bar stays full.
        Item {
          id: control
          readonly property bool asBar: page.working
          readonly property string action: page.busy || page.state === "installed" ? ""
            : (page.state === "available" || page.state === "battery" || (page.state === "failed" && page.offered)) ? "install"
            : "check"
          // A low battery still downloads; the install waits for the charge.
          readonly property bool usable: action === "check" || action === "install"
          readonly property color ink: page.settings ? page.settings.text : "white"
          readonly property color accent: page.settings ? page.settings.accent : "white"
          readonly property bool sweeping: page.state === "preparing" || page.state === "finishing"
          readonly property string left: !asBar || sweeping ? "" : Math.floor(page.level * 100) + " %"
          readonly property string right: !asBar ? ""
            : page.state === "waiting" ? page.t("update.waiting")
            : sweeping ? page.headline : page.etaText
          visible: asBar || action !== ""
          width: asBar ? parent.width : Math.min(parent.width, buttonText.implicitWidth + Style.space(40))
          height: Style.space(44)
          Behavior on width { NumberAnimation { duration: Style.duration(250); easing.type: Easing.InOutCubic } }

          Rectangle {
            anchors.fill: parent
            color: !control.asBar && control.action === "install" && control.usable ? control.accent : "transparent"
            border.width: 2
            border.color: control.ink
            opacity: control.asBar || control.usable ? 1 : 0.45
          }
          Rectangle {
            id: fill
            visible: control.asBar && !control.sweeping
            x: 2; y: 2
            height: parent.height - 4
            width: (parent.width - 4) * page.level
            color: control.accent
            Behavior on width { NumberAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
          }
          Rectangle {
            id: sweep
            visible: control.asBar && control.sweeping
            y: 2
            height: parent.height - 4
            width: (parent.width - 4) * 0.25
            color: control.accent
            SequentialAnimation on x {
              running: sweep.visible
              loops: Animation.Infinite
              NumberAnimation { from: 2; to: control.width - sweep.width - 2; duration: 900; easing.type: Easing.InOutQuad }
              NumberAnimation { from: control.width - sweep.width - 2; to: 2; duration: 900; easing.type: Easing.InOutQuad }
            }
          }
          // The bar's words: in the text's colour over the empty part and in
          // the background's over the filled part, so both stay readable.
          Repeater {
            model: control.asBar ? 2 : 0
            Item {
              required property int index
              x: 2; y: 2
              height: control.height - 4
              width: index === 0 ? control.width - 4 : (control.sweeping ? 0 : fill.width)
              clip: index === 1
              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                text: control.left
                color: index === 0 ? control.ink : Commons.Color.background
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.weight: Font.DemiBold
              }
              Text {
                x: control.width - 4 - Style.space(12) - width
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, control.width - Style.space(100))
                elide: Text.ElideRight
                text: control.right
                color: index === 0 ? control.ink : Commons.Color.background
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }
            }
          }
          Text {
            id: buttonText
            visible: !control.asBar
            anchors.centerIn: parent
            text: control.action === "install"
              ? page.t(page.state === "failed" ? "update.tryAgain" : page.downloaded ? "update.installNow"
                       : page.batteryLow ? "update.downloadNow" : "update.install")
              : page.t("update.checkNow")
            color: control.action === "install" && control.usable ? Commons.Color.background : control.ink
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.weight: Font.DemiBold
          }
          TapHandler {
            enabled: !control.asBar && control.usable
            onTapped: control.action === "install" ? page.install() : page.check()
          }
        }
      }
    }
  }
}
