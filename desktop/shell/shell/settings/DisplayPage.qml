import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../plugins/status" as StatusParts

// Display: brightness (and following the light, where there is a sensor) and
// rotation lock, through the commands the control center uses; Night Light,
// Text Size (Monitors' control, now here), Auto-Lock and the refresh rate.
Item {
  id: page

  property var settings: null
  // Its data read: Settings shows it (and slides it in) only then.
  readonly property bool ready: brightnessDone && autoDone
  property bool brightnessDone: false
  property bool autoDone: false

  width: parent ? parent.width : 0
  height: column.height

  StatusParts.RotationLock { id: rotation }

  property int brightness: -1     // percent, -1 until read (or no backlight)
  property bool autoAvailable: false
  property bool autoOn: false

  Process {
    id: brightnessRead
    running: true
    command: ["omarchy-brightness-display"]
    stdout: StdioCollector {
      onStreamFinished: {
        var value = parseInt(String(text).trim(), 10)
        page.brightness = isNaN(value) ? -1 : value
        page.brightnessDone = true
      }
    }
  }
  Process {
    id: autoRead
    running: true
    command: ["bash", "-c", "omarchy-auto-brightness available && omarchy-auto-brightness status"]
    stdout: StdioCollector {
      onStreamFinished: {
        page.autoAvailable = /auto-brightness: (on|off)/.test(text)
        page.autoOn = /auto-brightness: on/.test(text)
        page.autoDone = true
      }
    }
  }

  // As the control center sets it: no OSD, and one command for a burst of moves.
  // The screen follows the finger while it drags: one write at a time, and
  // a level moved to during a write is written as soon as that one ends.
  property bool brightnessQueued: false
  function setBrightness(value) {
    page.brightness = Math.max(1, Math.min(100, Math.round(value * 100)))
    writeBrightness()
  }
  function writeBrightness() {
    if (brightnessSet.running) { page.brightnessQueued = true; return }
    page.brightnessQueued = false
    brightnessSet.command = ["omarchy-brightness-display", "--no-osd", page.brightness + "%"]
    brightnessSet.running = true
  }
  Process {
    id: brightnessSet
    onRunningChanged: if (!running && page.brightnessQueued) page.writeBrightness()
  }

  // ---------------------------------------------------------- atomOS
  // Night Light: the shell's orange filter (atom/NightLight.qml), which reads
  // the same file and follows it as it changes.
  readonly property string nightPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/asjunx/nightlight.json"
  property var night: ({ enabled: false, intensity: 0.5, schedule: false, from: "20:00", to: "07:00" })
  FileView {
    id: nightFile
    path: page.nightPath
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: { try { var c = JSON.parse(text()); page.night = Object.assign({ enabled: false, intensity: 0.5, schedule: false, from: "20:00", to: "07:00" }, c) } catch (e) {} }
  }
  function setNight(key, value) {
    var n = Object.assign({}, page.night)
    n[key] = value
    page.night = n
    nightFile.setText(JSON.stringify(n, null, 2) + "\n")
  }
  readonly property var startTimes: ["18:00", "19:00", "20:00", "21:00", "22:00", "23:00"]
  readonly property var endTimes: ["05:00", "06:00", "07:00", "08:00", "09:00"]
  function nextOf(list, value) { var i = list.indexOf(value); return list[(i + 1) % list.length] }

  // Auto-Lock: the shell's idle lock (shell.json "idle": { "lock": seconds }).
  // Text size: 12 px is the shell's own size; 20 is the largest it takes.
  readonly property var textStops: [9, 10, 11, 12, 14, 16, 18, 20]
  function setTextSize(px) {
    if (px === Style.font.baseSize) return
    Quickshell.execDetached(["omarchy-display-text-size", String(px)])
  }

  // A slider with an etch at each value it can be set to, which it settles
  // on: the value over it, a few of them under it.
  component Detents: Item {
    id: det
    // The page's colours: an inline component does not see the page's ids.
    property var settings: null
    property var choices: []
    property var value
    // Only a value among the choices marks one (Auto-Lock's); otherwise the
    // nearest does (a text size set off-notch from the command line).
    property bool exact: false
    property var label: function(v) { return String(v) }
    property var marks: [0, Math.floor((det.count - 1) / 2), det.count - 1]
    property var markLabel: function(i) { return det.label(det.choices[i]) }
    property var markSize: function(i) { return Style.font.caption }
    signal chosen(var value)

    width: parent ? parent.width : 0
    height: Style.space(96)
    readonly property int count: choices.length
    readonly property int at: {
      var i = choices.indexOf(value)
      if (i >= 0 || exact) return Math.max(0, i)
      var best = 0
      for (var k = 1; k < choices.length; k++)
        if (Math.abs(choices[k] - value) < Math.abs(choices[best] - value)) best = k
      return best
    }
    property real dragAt: -1
    readonly property real shown: dragAt >= 0 ? dragAt : at
    readonly property color ink: det.settings ? det.settings.text : "white"
    function indexAt(x) { return Math.max(0, Math.min(count - 1, Math.round((x - track.x) / track.width * (count - 1)))) }

    Text {
      x: Style.space(14); y: Style.space(12)
      text: det.count > 0 ? det.label(det.choices[Math.round(det.shown)]) : ""
      color: det.ink
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.weight: Font.DemiBold
    }
    Item {
      id: track
      x: Style.space(24)
      y: Style.space(48)
      width: parent.width - Style.space(48)
      height: Style.space(28)
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Style.space(6)
        color: det.settings ? det.settings.line : "gray"
      }
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * det.shown / Math.max(1, det.count - 1); height: Style.space(6)
        color: det.settings ? det.settings.accent : "white"
      }
      // The etches.
      Repeater {
        model: det.count
        Rectangle {
          required property int index
          x: track.width * index / Math.max(1, det.count - 1) - width / 2
          y: parent.height - Style.space(2)
          width: 2; height: Style.space(10)
          color: det.ink
          opacity: index <= det.shown ? 0.9 : 0.4
        }
      }
      Rectangle {
        x: track.width * det.shown / Math.max(1, det.count - 1) - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(18); height: Style.space(18)
        color: det.ink
        Behavior on x { enabled: det.dragAt < 0; NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      }
    }
    Repeater {
      model: det.count > 1 ? det.marks : []
      Text {
        required property int modelData
        x: track.x + track.width * modelData / (det.count - 1) - width / 2
        y: track.y + track.height + Style.space(6)
        text: det.markLabel(modelData)
        color: det.settings ? det.settings.faint : "gray"
        font.family: Style.font.family
        font.pixelSize: det.markSize(modelData)
      }
    }
    MouseArea {
      anchors.fill: parent
      preventStealing: true
      onPressed: function(mouse) { det.dragAt = det.indexAt(mouse.x) }
      onPositionChanged: function(mouse) {
        if (!pressed) return
        var x = Math.max(track.x, Math.min(track.x + track.width, mouse.x))
        det.dragAt = (x - track.x) / track.width * (det.count - 1)
      }
      onReleased: function(mouse) {
        var i = det.indexAt(mouse.x)
        det.dragAt = -1
        det.chosen(det.choices[i])
      }
      onCanceled: det.dragAt = -1
    }
  }

  readonly property var lockChoices: [60, 120, 300, 600, 900, 1800, 0]
  function lockLabel(seconds) { return seconds === 0 ? Commons.I18n.t("atom.never") : Commons.I18n.tn("atom.minutesN", seconds / 60).replace("%1", seconds / 60) }
  property int lockSeconds: -1
  Process {
    running: true
    command: ["python3", "-c", "import json,os;p=os.path.expanduser('~/.config/omarchy-ipad/shell.json');d=json.load(open(p)) if os.path.exists(p) else {};print(int((d.get('idle') or {}).get('lock',300)))"]
    stdout: StdioCollector { onStreamFinished: { var v = parseInt(String(text).trim()); page.lockSeconds = isNaN(v) ? 300 : v } }
  }
  function setLock(seconds) {
    if (page.lockSeconds === seconds) return
    page.lockSeconds = seconds
    Quickshell.execDetached(["atomos-autolock", String(seconds)])
  }

  // atomOS: the refresh rate (atomos-display): 30, 60 or 120 Hz, the panel's
  // own nearest mode. Low Power Mode holds it at 30 Hz meanwhile.
  property var display: ({ chosen: 120, current: null, offered: [], lowPower: false })
  Process {
    id: displayRead
    running: true
    command: ["atomos-display", "status"]
    stdout: StdioCollector { onStreamFinished: { try { page.display = JSON.parse(text) } catch (e) {} } }
  }
  Process {
    id: displaySet
    onExited: displayRead.running = true
  }
  function setRefresh(rate) {
    page.display = Object.assign({}, page.display, { chosen: rate })
    displaySet.command = ["atomos-display", "refresh", String(rate)]
    displaySet.running = true
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.nightLight")
      SettingsItem {
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.nightLight")
        detail: Commons.I18n.t("atom.nightLightDetail")
        isSwitch: true
        switchOn: !!page.night.enabled
        onActivated: page.setNight("enabled", !page.night.enabled)
      }
      SettingsSlider {
        settings: page.settings
        glyph: "󰔎"
        level: Number(page.night.intensity)
        onMoved: function(value) { page.setNight("intensity", Math.round(value * 100) / 100) }
      }
      SettingsItem {
        settings: page.settings
        label: Commons.I18n.t("atom.onSchedule")
        detail: Commons.I18n.t("atom.onScheduleDetail")
        isSwitch: true
        switchOn: !!page.night.schedule
        onActivated: page.setNight("schedule", !page.night.schedule)
      }
      SettingsItem {
        settings: page.settings
        usable: !!page.night.schedule
        label: Commons.I18n.t("atom.turnsOn")
        value: page.night.from
        opens: true
        onActivated: page.setNight("from", page.nextOf(page.startTimes, page.night.from))
      }
      SettingsItem {
        settings: page.settings
        usable: !!page.night.schedule
        label: Commons.I18n.t("atom.turnsOff")
        value: page.night.to
        opens: true
        onActivated: page.setNight("to", page.nextOf(page.endTimes, page.night.to))
      }
    }

    // Text Size: the one size for the shell, GTK apps and the terminals
    // (omarchy-display-text-size), the control Monitors had.
    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("atom.textSize")
      Detents {
        settings: page.settings
        choices: page.textStops
        value: Style.font.baseSize
        label: function(px) { return px === 12 ? Commons.I18n.t("atom.textSizeDefault").replace("%1", px) : Commons.I18n.t("atom.textSizePx").replace("%1", px) }
        marks: [0, page.textStops.length - 1]
        markLabel: function(i) { return "A" }
        markSize: function(i) { return i === 0 ? Style.font.caption : Style.font.display }
        onChosen: function(px) { page.setTextSize(px) }
      }
    }

    // Auto-Lock: an etch at each time it can be set to (Never at the far end).
    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("atom.autoLock")
      Detents {
        settings: page.settings
        choices: page.lockChoices
        value: page.lockSeconds
        exact: true
        label: function(seconds) { return page.lockLabel(seconds) }
        onChosen: function(seconds) { page.setLock(seconds) }
      }
    }

    // Refresh Rate: how many times a second the screen is drawn.
    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("atom.refreshRate")
      Repeater {
        model: [30, 60, 120]
        SettingsItem {
          required property var modelData
          required property int index
          settings: page.settings
          first: index === 0
          label: modelData + " Hz"
          detail: modelData === 120 ? Commons.I18n.t("atom.refresh120") : modelData === 30 ? Commons.I18n.t("atom.refresh30") : ""
          checked: page.display.chosen === modelData
          usable: !page.display.lowPower
          onActivated: page.setRefresh(modelData)
        }
      }
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      visible: text !== ""
      text: page.display.lowPower ? Commons.I18n.t("atom.refreshLowPower")
        : page.display.current && page.display.current !== page.display.chosen ? Commons.I18n.t("atom.refreshNearest").replace("%1", page.display.current) : ""
      color: page.settings ? page.settings.faint : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("settings.brightness")
      visible: page.brightness >= 0
      SettingsSlider {
        settings: page.settings
        first: true
        glyph: "󰃞"
        level: page.brightness / 100
        onMoved: function(value) { page.setBrightness(value) }
      }
      SettingsItem {
        visible: page.autoAvailable
        settings: page.settings
        label: Commons.I18n.t("settings.autoBrightness")
        isSwitch: true
        switchOn: page.autoOn
        onActivated: {
          page.autoOn = !page.autoOn
          Quickshell.execDetached(["omarchy-auto-brightness", page.autoOn ? "on" : "off"])
        }
      }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      SettingsItem {
        settings: page.settings
        first: true
        label: Commons.I18n.t("settings.rotationLock")
        usable: rotation.sensor
        isSwitch: true
        switchOn: rotation.locked
        onActivated: {
          Quickshell.execDetached(["omarchy-rotation-lock", rotation.locked ? "off" : "on"])
          rotation.locked = !rotation.locked
        }
      }
    }
  }
}
