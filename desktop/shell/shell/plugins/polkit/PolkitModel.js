function promptLooksFingerprint(text) {
  var s = String(text || "").toLowerCase()
  return s.indexOf("finger") !== -1 || s.indexOf("fprint") !== -1 || s.indexOf("swipe") !== -1
}

function fingerprintConfiguredFromPamConfig(raw) {
  // Fingerprint is available whenever pam_fprintd appears anywhere in the auth
  // stack — it need not be the first module. A clamshell gate (pam_exec) may
  // legitimately precede it to skip fingerprint while the lid is closed.
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].replace(/^\s+|\s+$/g, "")
    if (!line || line.charAt(0) === "#") continue
    if (!line.match(/^auth\s+/)) continue
    if (line.indexOf("pam_fprintd.so") !== -1) return true
  }
  return false
}

function authorizationLabel(message, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  var text = String(message || "")
  var match = text.match(/^Authentication is (?:needed|required) to run [`']([^`']+)[`'] as /i)
  return match ? t("polkit.authorizeRunning", "Authorize running '%1'").replace("%1", match[1]) : text
}

// atomOS: what the password window says, as an iPad's does: what asks (the
// title) and why it asks (the explanation), from the action being
// authorized. atomOS's own actions (os.atomos.policy) and the system's usual
// ones have words of their own; anything else says what polkit says.
// "atomos.sudo" is sudo in a window of Invoke (atomos-askpass), COMMAND what
// asked.
var OWN = {
  "os.atomos.update.install": ["auth.updateTitle", "auth.updateBody"],
  "os.atomos.update.channel": ["auth.channelTitle", "auth.channelBody"],
  "os.atomos.wine.install": ["auth.wineTitle", "auth.wineBody"],
  "os.atomos.password": ["auth.passwordTitle", "auth.passwordBody"],
  "atomos.sudo": ["auth.sudoTitle", "auth.sudoBody"]
}
var FAMILIES = [
  ["org.freedesktop.NetworkManager.", "auth.networkTitle", "auth.networkBody"],
  ["org.freedesktop.timedate1.", "auth.timeTitle", "auth.timeBody"],
  ["org.freedesktop.login1.", "auth.powerTitle", "auth.powerBody"],
  ["org.freedesktop.udisks2.", "auth.storageTitle", "auth.storageBody"],
  ["org.bluez.", "auth.bluetoothTitle", "auth.bluetoothBody"],
  ["org.freedesktop.locale1.", "auth.languageTitle", "auth.languageBody"],
  ["org.freedesktop.hostname1.", "auth.nameTitle", "auth.nameBody"]
]

function explain(actionId, message, command, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english !== undefined ? english : key }
  var id = String(actionId || "")
  var own = OWN[id]
  if (own) return { title: t(own[0]), body: t(own[1]).replace("%1", String(command || "").split(/\s+/)[0] || "Invoke") }
  for (var i = 0; i < FAMILIES.length; i++) {
    if (id.indexOf(FAMILIES[i][0]) === 0) return { title: t(FAMILIES[i][1]), body: t(FAMILIES[i][2]) }
  }
  var text = String(message || "")
  // pkexec: "Authentication is needed to run `/usr/bin/x' as the super user".
  var run = text.match(/^Authentication is (?:needed|required) to run [`']([^`']+)[`'] as /i)
  if (run) {
    var program = run[1].split("/").pop()
    return { title: t("auth.allowTitle"), body: t("auth.allowBody").replace("%1", program) }
  }
  // systemd: "Authentication is required to start 'x.service'."
  var unit = text.match(/^Authentication is required to (start|stop|restart|reload) '([^']+)'/i)
  if (unit) return { title: t("auth.serviceTitle"), body: t("auth.serviceBody").replace("%1", unit[2].replace(/\.service$/, "")) }
  return { title: t("auth.genericTitle"), body: text || t("polkit.authenticationNeeded") }
}

if (typeof module !== "undefined") {
  module.exports = {
    promptLooksFingerprint: promptLooksFingerprint,
    fingerprintConfiguredFromPamConfig: fingerprintConfiguredFromPamConfig,
    authorizationLabel: authorizationLabel,
    explain: explain
  }
}
