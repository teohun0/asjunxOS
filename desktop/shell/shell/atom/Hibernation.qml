import QtQuick
import Quickshell
import Quickshell.Wayland

// atomOS 1.1.4: three apps stay running in the background. The app on screen
// and the three used last before it run as ever; any other open app is
// hibernated (/usr/libexec/atomos-hibernate): frozen, so it takes no processor
// time, and its memory handed to zram, compressed. Its window stays as it
// was. Brought back (dock, App Library, overview), it is woken before it is
// shown and carries on where it was.
//
// Never hibernated: terminals (Invoke may be running a long job, as Claude
// Code does), and an app playing sound (atomos-hibernate leaves it running).
// An app is one desktop entry, all its windows together, as the dock counts.
Scope {
  id: root

  property var dock: null                 // AtomDock: entryFor()
  readonly property int awake: 3          // background apps that keep running
  property var recent: []                 // app ids, the one used last first
  property var asleep: ({})               // app id -> the names its scope may have
  // Nothing is hibernated until the shell has been up a few seconds: by then
  // thaw-all (below) has run, and the apps used meanwhile are known.
  property bool started: false
  Timer { interval: 5000; running: true; onTriggered: { root.started = true; root.review() } }

  function entryOf(toplevel) { return dock && toplevel ? dock.entryFor(toplevel.appId) : null }
  function idOf(toplevel) {
    var entry = entryOf(toplevel)
    return entry ? entry.id : String(toplevel && toplevel.appId || "")
  }
  // What uwsm-app may have named the app's scope: the desktop id, the
  // window's app id, or the command it ran.
  function namesOf(toplevel) {
    var entry = entryOf(toplevel)
    var names = [String(toplevel.appId || "")]
    if (entry) {
      names.push(entry.id)
      var command = entry.command && entry.command.length ? String(entry.command[0]) : ""
      if (command !== "") names.push(command.split("/").pop())
    }
    return names.filter(function(n) { return n !== "" })
  }
  function exempt(toplevel) {
    var entry = entryOf(toplevel)
    var categories = entry && entry.categories ? entry.categories : []
    for (var i = 0; i < categories.length; i++)
      if (String(categories[i]) === "TerminalEmulator") return true
    return ["foot", "org.omarchy.settings"].indexOf(idOf(toplevel)) >= 0
  }

  function wake(id) {
    var names = asleep[id]
    if (!names) return
    var next = Object.assign({}, asleep)
    delete next[id]
    asleep = next
    Quickshell.execDetached(["/usr/libexec/atomos-hibernate", "thaw"].concat(names))
  }
  function hibernate(id, toplevel) {
    var next = Object.assign({}, asleep)
    next[id] = namesOf(toplevel)
    asleep = next
    Quickshell.execDetached(["/usr/libexec/atomos-hibernate", "freeze"].concat(next[id]))
  }

  // An app is used: it goes to the front, woken first if it slept.
  function used(toplevel) {
    if (!toplevel) return
    var id = idOf(toplevel)
    if (id === "") return
    wake(id)
    recent = [id].concat(recent.filter(function(x) { return x !== id }))
    Qt.callLater(review)
  }

  function review() {
    if (!started) return
    var open = ({})
    var all = ToplevelManager.toplevels.values
    for (var i = 0; i < all.length; i++) {
      var id = idOf(all[i])
      if (id !== "" && !open[id]) open[id] = all[i]
    }
    // Closed apps leave the list; an app opened without being used yet goes last.
    var order = recent.filter(function(x) { return !!open[x] })
    for (var key in open) if (order.indexOf(key) < 0) order.push(key)
    recent = order
    var forgotten = Object.assign({}, asleep)
    for (var gone in forgotten) if (!open[gone]) delete forgotten[gone]
    if (Object.keys(forgotten).length !== Object.keys(asleep).length) asleep = forgotten

    var active = ToplevelManager.activeToplevel ? idOf(ToplevelManager.activeToplevel) : ""
    var kept = 0
    for (var j = 0; j < order.length; j++) {
      var app = order[j]
      if (app === active || exempt(open[app])) { wake(app); continue }
      if (kept < awake) { kept++; wake(app); continue }
      if (!asleep[app]) hibernate(app, open[app])
    }
  }

  Connections {
    target: ToplevelManager
    function onActiveToplevelChanged() { root.used(ToplevelManager.activeToplevel) }
  }
  Connections {
    target: ToplevelManager.toplevels
    function onValuesChanged() { Qt.callLater(root.review) }
  }

  // The shell starting (again): nothing stays frozen with nobody to wake it.
  Component.onCompleted: Quickshell.execDetached(["/usr/libexec/atomos-hibernate", "thaw-all"])
}
