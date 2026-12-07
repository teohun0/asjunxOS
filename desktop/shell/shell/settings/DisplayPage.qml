import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../plugins/status" as StatusParts

// Display: brightness (and following the light, where there is a sensor) and
// rotation lock, through the commands the control center uses; the menu's
// display rows (Night Light, Monitors, ...) follow under it.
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
  readonly property var lockChoices: [60, 120, 300, 600, 900, 1800, 0]
  function lockLabel(seconds) { return seconds === 0 ? Commons.I18n.t("atom.never") : Commons.I18n.tn("atom.minutesN", seconds / 60).replace("%1", seconds / 60) }
  property int lockSeconds: -1
  Process {
    running: true
    command: ["python3", "-c", "import json,os;p=os.path.expanduser('~/.config/omarchy-ipad/shell.json');d=json.load(open(p)) if os.path.exists(p) else {};print(int((d.get('idle') or {}).get('lock',300)))"]
    stdout: StdioCollector { onStreamFinished: { var v = parseInt(String(text).trim()); page.lockSeconds = isNaN(v) ? 300 : v } }
  }
  function setLock(seconds) {
    page.lockSeconds = seconds
    Quickshell.execDetached(["atomos-autolock", String(seconds)])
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

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: Commons.I18n.t("atom.autoLock")
      Repeater {
        model: page.lockChoices
        SettingsItem {
          required property var modelData
          required property int index
          settings: page.settings
          first: index === 0
          label: page.lockLabel(modelData)
          checked: page.lockSeconds === modelData
          onActivated: page.setLock(modelData)
        }
      }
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
