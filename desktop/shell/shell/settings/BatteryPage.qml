import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../atom" as Atom

// atomOS: Settings › Battery (also a tap on the battery in the control
// center). The battery as it is now and what charges it; Low Power Mode
// (atomos-power); and what the USB cable is used for (atomos-usb-mode):
// charging only, or charging and file transfer, which every start begins in
// so a tethered start from the computer works.
Item {
  id: page

  property var settings: null
  function t(key) { return Commons.I18n.t(key) }
  width: parent ? parent.width : 0
  height: column.height
  readonly property bool ready: power.level >= 0 || readTimer.done

  Atom.PowerInput { id: power; interval: 4000 }
  Timer { id: readTimer; property bool done: false; interval: 800; running: true; onTriggered: done = true }

  // Low Power Mode: what atomos-power keeps (~/.config/atomos/power.json),
  // watched, so a change made elsewhere shows here.
  property bool lowPower: false
  property bool lowPending: false
  FileView {
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atomos/power.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { page.lowPower = !!JSON.parse(text()).lowPower } catch (e) { page.lowPower = false }; page.lowPending = false }
    onLoadFailed: page.lowPower = false
  }
  function setLowPower(on) {
    page.lowPower = on
    page.lowPending = true
    Quickshell.execDetached(["atomos-power", "low", on ? "on" : "off"])
  }

  // The USB cable: charging only while /run/atomos/usb-charging-only exists.
  property string usbMode: "media"
  FileView {
    id: usbFlag
    path: "/run/atomos/usb-charging-only"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: page.usbMode = "charging"
    onLoadFailed: page.usbMode = "media"
  }
  function setUsb(mode) {
    page.usbMode = mode
    Quickshell.execDetached(["pkexec", "/usr/libexec/atomos-usb-mode", mode])
    usbRecheck.restart()
  }
  Timer { id: usbRecheck; interval: 1500; onTriggered: usbFlag.reload() }

  function watts(w) { return w < 0 ? "–" : (w < 10 ? w.toFixed(1) : Math.round(w)) + " W" }
  readonly property string stateText: power.state === "Charging" ? page.t("battery.charging")
    : power.state === "Full" ? page.t("battery.full")
    : power.pluggedIn ? page.t("battery.pluggedIn") : page.t("battery.onBattery")

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    // The battery: a big level, its state, and the power in and out.
    Rectangle {
      width: parent.width
      height: hero.height + Style.space(36)
      color: page.settings ? page.settings.fill : "transparent"
      border.width: 1
      border.color: page.settings ? page.settings.line : "gray"
      Row {
        id: hero
        x: Style.space(18); y: Style.space(18)
        width: parent.width - Style.space(36)
        spacing: Style.space(20)
        // A slab battery, filled to its level.
        Item {
          width: Style.space(120); height: Style.space(56)
          anchors.verticalCenter: parent.verticalCenter
          Rectangle {
            id: batteryOutline
            width: parent.width - Style.space(8); height: parent.height
            color: "transparent"
            border.width: 3
            border.color: page.settings ? page.settings.text : "white"
            Rectangle {
              x: 5; y: 5
              height: parent.height - 10
              width: Math.max(0, (parent.width - 10) * Math.max(0, power.level) / 100)
              color: page.lowPower ? "#e0b000" : power.level >= 0 && power.level <= 20 && !power.charging ? Commons.Color.urgent : (page.settings ? page.settings.accent : "white")
            }
          }
          Rectangle {
            anchors.left: batteryOutline.right
            anchors.verticalCenter: batteryOutline.verticalCenter
            width: Style.space(6); height: Style.space(20)
            color: page.settings ? page.settings.text : "white"
          }
        }
        Column {
          width: hero.width - Style.space(140)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(6)
          Text {
            text: power.level >= 0 ? power.level + "%" : "–"
            color: page.settings ? page.settings.text : "white"
            font.family: Style.font.family
            font.pixelSize: Style.font.display
            font.weight: Font.DemiBold
          }
          Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: page.stateText
            color: page.settings ? page.settings.dim : "gray"
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
          }
        }
      }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: page.t("battery.power")
      SettingsItem {
        settings: page.settings
        first: true
        glyph: "󰚥"
        label: page.t("battery.powerIn")
        detail: page.t("battery.powerInDetail")
        value: power.inputWatts >= 0 ? page.watts(power.inputWatts)
          : power.pluggedIn && power.inputLimitAmps > 0 ? page.t("battery.upTo").replace("%1", power.inputLimitAmps.toFixed(1) + " A")
          : power.pluggedIn ? page.t("battery.connected") : page.t("battery.notConnected")
      }
      SettingsItem {
        settings: page.settings
        glyph: power.charging ? "󰂄" : "󰁹"
        label: power.charging ? page.t("battery.intoBattery") : page.t("battery.fromBattery")
        value: page.watts(power.batteryWatts)
      }
      SettingsItem {
        visible: power.health >= 0
        settings: page.settings
        glyph: "󰂀"
        label: page.t("battery.health")
        detail: page.t("battery.healthDetail")
        value: power.health + "%"
      }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      SettingsItem {
        settings: page.settings
        first: true
        label: page.t("battery.lowPower")
        detail: page.t("battery.lowPowerDetail")
        isSwitch: true
        switchOn: page.lowPower
        onActivated: page.setLowPower(!page.lowPower)
      }
    }

    SettingsBox {
      settings: page.settings
      width: parent.width
      title: page.t("battery.usb")
      SettingsItem {
        settings: page.settings
        first: true
        label: page.t("battery.usbMedia")
        detail: page.t("battery.usbMediaDetail")
        checked: page.usbMode === "media"
        onActivated: page.setUsb("media")
      }
      SettingsItem {
        settings: page.settings
        label: page.t("battery.usbCharging")
        detail: page.t("battery.usbChargingDetail")
        checked: page.usbMode === "charging"
        onActivated: page.setUsb("charging")
      }
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: page.t("battery.usbNote")
      color: page.settings ? page.settings.faint : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
  }
}
