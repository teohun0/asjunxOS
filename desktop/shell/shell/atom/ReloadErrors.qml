import QtQuick
import Quickshell
import qs.Commons as Commons

// atomOS: the desktop's own errors, said in a sentence. When a change to the
// shell's files cannot load (an update replacing them while it runs, a
// widget with a mistake), Quickshell opens a window with its whole error
// list. In its place a notification says what happened; with Developers
// ONLY!! › Verbose Errors (atomos-verbose-errors) the list itself comes
// under it, as the system's own words. A change that loads says nothing,
// where Quickshell would show "reloaded".
Scope {
  id: root

  function hidePopup() {
    if (typeof Quickshell.inhibitReloadPopup === "function") Quickshell.inhibitReloadPopup()
  }

  Connections {
    target: Quickshell
    function onReloadCompleted() { root.hidePopup() }
    function onReloadFailed(errorString) {
      root.hidePopup()
      var words = String(errorString || "").trim()
      if (words.length > 4000) words = words.slice(0, 4000) + "…"
      Quickshell.execDetached(["sh", "-c",
        "if [ -e \"$HOME/.local/state/omarchy/toggles/verbose-errors\" ] && [ -n \"$4\" ]; then body=\"$2\n\n$4\"; else body=\"$2\"; fi;" +
        " exec notify-send -u critical -a \"$3\" -i dialog-error \"$1\" \"$body\"",
        "atomos-reload-error", Commons.I18n.t("errors.reloadTitle"), Commons.I18n.t("errors.reloadBody"), "atomOS", words])
    }
  }
}
