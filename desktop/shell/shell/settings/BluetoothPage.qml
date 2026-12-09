import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs.Commons
import qs.Commons as Commons
import "../plugins/panels/bluetooth/Model.js" as BluetoothModel

// Bluetooth: the switch (and, while it is off, what Bluetooth is for), my
// devices (a tap connects or disconnects), the devices nearby while it is on
// (a tap pairs), and how they are named, through the commands the control
// center uses. The lists hold plain rows (an address and a name), never
// BlueZ's device objects, which go away at any moment.
Item {
  id: page

  property var settings: null
  readonly property var host: settings ? settings.host : null

  width: parent ? parent.width : 0
  height: column.height

  readonly property var adapter: Bluetooth.defaultAdapter
  // The adapter as BlueZ has it: powering up counts as on.
  readonly property bool adapterOn: !!adapter && (adapter.enabled
    || (typeof BluetoothAdapterState !== "undefined" && adapter.state === BluetoothAdapterState.Enabling))
  // What the switch shows. Flipped a moment ago (here, or on this page before
  // it was left and opened again), the choice shows until BlueZ agrees or ten
  // seconds pass: the adapter takes a while to power up and is briefly gone
  // while it does, which showed Off for a Bluetooth that was on.
  readonly property bool powered: {
    var wanted = host ? host.bluetoothWanted : ""
    var recent = host && (Date.now() - host.bluetoothWantedAt) < 10000 && page.clock >= 0
    if (wanted !== "" && recent && (wanted === "on") !== page.adapterOn) return wanted === "on"
    if (!adapter && confirmed !== "") return confirmed === "on"
    return page.adapterOn
  }
  // Ticks while a choice waits, so `powered` looks again when it runs out.
  property real clock: 0
  Timer {
    interval: 1000; repeat: true
    running: !!page.host && page.host.bluetoothWanted !== "" && (Date.now() - page.host.bluetoothWantedAt) < 11000
    onTriggered: page.clock = Date.now()
  }
  // The rfkill state, as omarchy-bluetooth-power keeps it, for a page opened
  // while BlueZ has no adapter to say.
  property string confirmed: ""
  Process {
    running: true
    command: ["omarchy-bluetooth-power", "is-on"]
    onExited: function(code) { page.confirmed = code === 0 ? "on" : "off" }
  }
  function flip() {
    var next = page.powered ? "off" : "on"
    if (page.host) { page.host.bluetoothWanted = next; page.host.bluetoothWantedAt = Date.now() }
    page.clock = Date.now()
    // As the control center switches it: the choice outlives a reboot.
    Quickshell.execDetached(["omarchy-bluetooth-power", next])
  }

  // Searching only while the page shows with Bluetooth on (the host ends it
  // after, and searches in bursts: Settings.qml).
  Component.onCompleted: if (host) host.bluetoothScan = page.powered
  Component.onDestruction: if (host) host.bluetoothScan = false
  onPoweredChanged: if (host) host.bluetoothScan = page.powered

  // How devices are named (~/.config/atomos/bluetooth.json).
  property var naming: ({ names: true, unnamed: false })
  readonly property string namingPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/bluetooth.json"
  FileView {
    id: namingFile
    path: page.namingPath
    printErrors: false
    onLoaded: { try { page.naming = Object.assign({ names: true, unnamed: false }, JSON.parse(text())) } catch (e) {} }
  }
  function setNaming(key, value) {
    var next = Object.assign({}, page.naming)
    next[key] = value
    page.naming = next
    namingWriter.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s\\n' \"$2\" > \"$1.tmp\" && mv \"$1.tmp\" \"$1\"",
                            "atomos-bluetooth-naming", page.namingPath, JSON.stringify(next)]
    namingWriter.running = true
    page.settle()
  }
  Process { id: namingWriter }

  readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []
  readonly property var groups: BluetoothModel.deviceLists(devices)

  function rowsOf(list, nearby) {
    var out = []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d) continue
      var address = String(d.address)
      var name = BluetoothModel.humanName(d)
      // Nearby, a device with no name of its own is only an address: left
      // out unless asked for.
      if (nearby && name === "" && !page.naming.unnamed) continue
      out.push({ address: address, label: page.naming.names && name !== "" ? name : address,
                 detail: page.naming.names || name === "" ? "" : name,
                 connected: !!d.connected, bonded: !!d.bonded, icon: String(d.icon || "") })
    }
    return out
  }
  readonly property var liveMine: rowsOf(groups.connected.concat(groups.known), false)
  readonly property var liveNearby: page.powered ? rowsOf(groups.discovered, true) : []

  // What the lists show: taken over every eight seconds, at once when a
  // device connects, pairs or goes, and never while the page scrolls, so a
  // row stays under the finger while signal strengths change around it.
  property var mine: []
  property var nearby: []
  property string shownState: ""
  function stateKey() {
    return page.liveMine.map(function(r) { return r.address + (r.connected ? "+" : "") }).join("|") + "/" + page.liveNearby.length
  }
  function settle() {
    if (page.settings && page.settings.scrolling) { settleLater.restart(); return }
    page.mine = page.liveMine
    page.nearby = page.liveNearby
    page.shownState = page.stateKey()
  }
  onLiveMineChanged: if (page.stateKey() !== page.shownState) settleSoon.restart()
  onLiveNearbyChanged: if (page.nearby.length === 0 || page.liveNearby.length === 0 || page.stateKey() !== page.shownState) settleSoon.restart()
  Timer { id: settleSoon; interval: 300; onTriggered: page.settle() }
  Timer { id: settleLater; interval: 700; onTriggered: page.settle() }
  Timer { interval: 8000; repeat: true; running: page.powered; onTriggered: page.settle() }

  // One action at a time, as in the control center: the address it is for and
  // what it does.
  property string busyAddress: ""
  property string busyAction: ""
  function act(row) {
    if (actionProc.running) return
    var action = row.connected ? "disconnect" : (row.bonded ? "connect" : "pair")
    page.busyAddress = row.address
    page.busyAction = action
    actionProc.command = ["omarchy-bluetooth-device", action, row.address]
    actionProc.running = true
  }
  Process {
    id: actionProc
    onExited: { page.busyAddress = ""; page.busyAction = "" }
  }

  function stateOf(row) {
    if (row.address === page.busyAddress) {
      return page.busyAction === "disconnect" ? Commons.I18n.t("bluetooth.disconnecting") : Commons.I18n.t("bluetooth.connecting")
    }
    return row.connected ? Commons.I18n.t("settings.connected") : (row.bonded ? Commons.I18n.t("settings.notConnected") : "")
  }

  function glyphFor(icon) {
    if (icon.indexOf("audio") >= 0 || icon.indexOf("headset") >= 0 || icon.indexOf("headphone") >= 0) return "󰋋"
    if (icon.indexOf("keyboard") >= 0) return "󰌌"
    if (icon.indexOf("mouse") >= 0) return "󰍽"
    if (icon.indexOf("phone") >= 0) return "󰍲"
    return "󰂯"
  }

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
        label: Commons.I18n.t("settings.bluetooth")
        isSwitch: true
        switchOn: page.powered
        usable: !!page.adapter || page.confirmed !== ""
        onActivated: page.flip()
      }
    }

    // Off: what Bluetooth is for; nothing nearby is searched for or shown.
    Text {
      visible: !page.powered
      width: parent.width
      wrapMode: Text.Wrap
      text: Commons.I18n.t("settings.bluetoothOffInfo")
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      lineHeight: 1.15
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.myDevices")
      visible: page.powered && page.mine.length > 0
      Repeater {
        model: page.mine
        SettingsItem {
          required property var modelData
          required property int index
          settings: page.settings
          first: index === 0
          glyph: page.glyphFor(modelData.icon)
          accent: modelData.connected
          label: modelData.label
          detail: modelData.detail
          value: page.stateOf(modelData)
          onActivated: page.act(modelData)
        }
      }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.otherDevices")
      visible: page.powered
      SettingsItem {
        visible: page.nearby.length === 0
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.searching")
        usable: false
      }
      Repeater {
        model: page.nearby
        SettingsItem {
          required property var modelData
          required property int index
          settings: page.settings
          first: index === 0
          glyph: page.glyphFor(modelData.icon)
          label: modelData.label
          detail: modelData.detail
          value: page.stateOf(modelData)
          onActivated: page.act(modelData)
        }
      }
    }

    // How devices are named, under the ones found.
    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.deviceNames")
      visible: page.powered
      SettingsItem {
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.showDeviceNames")
        detail: Commons.I18n.t("settings.showDeviceNamesDetail")
        isSwitch: true
        switchOn: page.naming.names !== false
        onActivated: page.setNaming("names", page.naming.names === false)
      }
      SettingsItem {
        settings: page.settings
        label: Commons.I18n.t("settings.showUnnamed")
        detail: Commons.I18n.t("settings.showUnnamedDetail")
        isSwitch: true
        switchOn: page.naming.unnamed === true
        onActivated: page.setNaming("unnamed", page.naming.unnamed !== true)
      }
    }
  }
}
