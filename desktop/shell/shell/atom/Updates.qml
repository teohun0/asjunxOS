import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Software Update in the background. It looks for an update every
// six hours (once a day in Low Power Mode), tells once when one is ready, and
// puts an installed update to use in this session (atomos-update-apply: the
// migrations, then the desktop started again in place; never while locked,
// so it waits for the unlock). The look and the install are root's
// (atomos-update-check.service, atomos-update.service); this only starts
// them and reads /run/atomos-update/status.json. Nothing runs while the
// screen is off: the shell is stopped then.
Scope {
  id: root

  property var status: ({})
  readonly property string state: status.state || ""
  readonly property bool busy: ["checking", "preparing", "downloading", "waiting", "installing", "finishing"].indexOf(state) >= 0
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")

  FileView {
    path: "/run/atomos-update/status.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { root.status = JSON.parse(text()) } catch (e) {} }
    onLoadFailed: root.status = ({})
  }

  // Which install is in use (atomos-update-apply writes it last), and the
  // version an "is ready" was last said for.
  property string appliedId: ""
  property bool appliedRead: false
  FileView {
    path: root.stateHome + "/atomos/update-applied"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var id = String(text()).trim()
      // Written while this shell runs: the update has just been put to use.
      if (root.appliedRead && id !== root.appliedId && id === String(root.status.id || ""))
        root.notify(Commons.I18n.t("update.inUseTitle").replace("%1", root.named(root.status.name, root.status.version)), Commons.I18n.t("update.inUseBody"))
      root.appliedId = id
      root.appliedRead = true
    }
    onLoadFailed: root.appliedRead = true
  }
  property string toldVersion: ""
  FileView {
    id: told
    path: root.stateHome + "/atomos/update-told"
    printErrors: false
    onLoaded: root.toldVersion = String(text()).trim()
  }

  // Low Power Mode (BatteryPage.qml, atomos-power) looks less often.
  property bool lowPower: false
  FileView {
    path: root.configHome + "/atomos/power.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { root.lowPower = !!JSON.parse(text()).lowPower } catch (e) { root.lowPower = false } }
    onLoadFailed: root.lowPower = false
  }

  // A version by its release (OsCard.pretty): never a build number.
  function pretty(v) {
    v = String(v || "").replace(/-[0-9]+$/, "")
    return v.replace(/\.r[0-9]+\.g[0-9a-f]+$/, "")
  }
  // "Hydrogen 1.1.2" for "atomOS %1 is ready": the GitHub release's name
  // (atomos-update), without the "atomOS " the sentence already has.
  function named(name, version) {
    var n = String(name || "")
    if (n === "") return "Hydrogen " + root.pretty(version)
    return n.indexOf("atomOS ") === 0 ? n.slice(7) : n
  }
  function notify(title, body) {
    Quickshell.execDetached(["notify-send", "-a", Commons.I18n.t("settings.softwareUpdate"), "-i", "system-software-update", title, body])
  }

  function check() {
    if (root.busy) return
    Quickshell.execDetached(["systemctl", "start", "--no-block", "atomos-update-check.service"])
  }
  function apply() {
    if (root.state === "installed" && root.appliedRead && String(root.status.id || "") !== root.appliedId)
      Quickshell.execDetached(["atomos-update-apply"])
  }

  onStateChanged: {
    if (root.state === "installed") root.apply()
    if (root.state === "available" && root.status.version && root.status.version !== root.toldVersion && root.status.version !== root.status.installed) {
      var element = root.status.notes && root.status.notes.name ? root.status.notes.name : "Hydrogen"
      root.notify(Commons.I18n.t("update.readyTitle").replace("%1", root.status.name ? root.named(root.status.name) : element + " " + root.pretty(root.status.version)),
                  Commons.I18n.t("update.readyBody"))
      root.toldVersion = root.status.version
      told.setText(root.status.version + "\n")
    }
  }

  // Each minute: an install waiting for the unlock, and a look when the last
  // one is old enough. The first look waits two minutes after the shell starts.
  property real started: Date.now()
  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: {
      root.apply()
      if (Date.now() - root.started < 120000) return
      var every = root.lowPower ? 86400 : 21600
      if (Date.now() / 1000 - (root.status.checked || 0) > every) root.check()
    }
  }

  ShellIpc {
    target: "atom.updates"
    function check(): void { root.check() }
    // atomOS 1.1.4: through sudo, with atomOS's password window (as Settings does).
    function install(): void {
      Quickshell.execDetached(["env", "SUDO_ASKPASS=/usr/libexec/atomos-askpass", "ATOMOS_AUTH_COMMAND=os.atomos.update.install",
                               "sudo", "-A", "/usr/libexec/atomos-update-start"])
    }
    function current(): string { return root.state }
  }
}
