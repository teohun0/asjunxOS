// Where each setting lives in the Settings window: sections, their groups
// and rows, in the order a person looks for them. What a row does comes from
// the Omarchy menu (omarchy-menu.jsonc): a row names a menu entry and takes
// its label, icon, `when`, `checked` and action from there, so the menu and
// Settings never disagree about what a setting does. Settings only decides
// where it lives.
//
// A row is one of:
//   { entry: "<menu id>" }            the entry as it is: a submenu opens as a
//                                     page (a list to pick one from when its
//                                     children carry `checked`), an action runs
//   { entry: "<menu id>", page: "<native page>" }
//                                     the entry, shown by Settings' own page
//   { toggle: ["<turns on>", "<turns off>"], label: "<i18n key>" }
//                                     a menu pair (X On / X Off, each shown
//                                     while it would change something) as one
//                                     switch: on while the second is shown
//   { page: "<native page>", label: "<i18n key>", icon: "<glyph>" }
//                                     a Settings page with no menu entry
//   { run: "<command>", label: "<i18n key>", icon: "<glyph>" }
//                                     a command with no menu entry (atomOS Setup)
// and may add `value: "<command>"`, whose first line is the row's current
// value where the entry itself does not say it.
//
// A section is { id, label, icon or iconEntry, groups: [{ label, rows }] },
// or a menu's children as they are (`menu`, Learn); `startsGroup` puts a
// gap before it in the list, as the sections fall into kinds;
// a group's label is an i18n key, or "" for none. `card` puts the row at the
// top of the section as a large card (the theme).

var SECTIONS = [
  {
    id: "wifi",
    label: "settings.wifi",
    icon: "󰖩",
    page: "wifi",
    groups: [
      { label: "settings.network", rows: [
        { entry: "setup.network.dns" },
        { entry: "trigger.tests.network-speedtest" }
      ] }
    ]
  },
  {
    id: "bluetooth",
    label: "settings.bluetooth",
    icon: "󰂯",
    page: "bluetooth",
    groups: []
  },
  {
    id: "appearance",
    label: "settings.appearance",
    startsGroup: true,
    iconEntry: "appearance",
    // atomOS: light or dark Neo-Brutalism (AppearancePage.qml). The theme,
    // background, font, icons, unlock look, Frosted Launcher and branding
    // are atomOS's own and not offered (their menu entries are hidden).
    page: "appearance",
    groups: [
      { label: "settings.style", rows: [
        { toggle: ["appearance.animations-on", "appearance.animations-off"], label: "settings.animations" }
      ] },
      { label: "settings.bar", rows: [
        { toggle: ["appearance.top-bar.show", "appearance.top-bar.hide"], label: "settings.showBar" },
        { entry: "appearance.top-bar.background" },
        { toggle: ["appearance.top-bar.indicators.battery-percentage-on", "appearance.top-bar.indicators.battery-percentage-off"], label: "settings.batteryPercentage" },
        { entry: "appearance.top-bar.indicators.clock" }
      ] },
      { label: "settings.windows", rows: [
        { toggle: ["appearance.windows.gaps-on", "appearance.windows.gaps-off"], label: "settings.windowGaps" },
        { entry: "appearance.windows.corners" },
        { entry: "appearance.windows.transparency" },
        { toggle: ["appearance.windows.one-window-ratio-on", "appearance.windows.one-window-ratio-off"], label: "settings.oneWindowRatio" }
      ] },
      { label: "settings.workspace", rows: [
        { entry: "appearance.workspace-layout" },
        { entry: "appearance.dock" }
      ] }
    ]
  },
  {
    id: "display",
    label: "settings.display",
    page: "display",
    icon: "󰍹",
    groups: [
      // atomOS: the language the system is shown in, and the screen saver,
      // here since General and Behaviour are gone.
      { label: "", rows: [
        { entry: "setup.language" },
        { toggle: ["trigger.toggle.screensaver-on", "trigger.toggle.screensaver-off"], label: "settings.screensaver" }
      ] },
      { label: "", rows: [
        // atomOS: Night Light, Auto-Lock and the refresh rate are on the page
        // above; the one built-in screen needs no Monitors page.
        { toggle: ["trigger.hardware.laptop-display-on", "trigger.hardware.laptop-display-off"], label: "settings.builtInDisplay" },
        { toggle: ["trigger.hardware.mirror-display-on", "trigger.hardware.mirror-display-off"], label: "settings.mirrorDisplays" },
        { toggle: ["trigger.hardware.hybrid-gpu-on", "trigger.hardware.hybrid-gpu-off"], label: "settings.hybridGpu" }
      ] }
    ]
  },
  {
    // atomOS: the time zone and automatic time (DateTimePage.qml), in place
    // of the menu's Timezone and Time (which only restarts time sync).
    id: "datetime",
    label: "settings.dateTime",
    icon: "󰥔",
    page: "datetime",
    groups: []
  },
  {
    id: "sound",
    label: "settings.sound",
    icon: "󰕾",
    page: "sound",
    groups: []
  },
  {
    // atomOS: the battery, Low Power Mode and what the USB cable is for
    // (BatteryPage.qml); a tap on the control center's battery opens it.
    id: "battery",
    label: "settings.battery",
    icon: "󰁹",
    page: "battery",
    groups: []
  },
  {
    id: "keyboard",
    label: "settings.keyboard",
    iconEntry: "setup.keyboard",
    groups: [
      { label: "settings.keyboard", rows: [
        // atomOS: the on-screen keyboard's languages, downloaded as needed
        // (KeyboardLanguagesPage.qml).
        { page: "keyboardlanguages", label: "settings.keyboardLanguages", icon: "󰗊", value: "atomos-keyboard-language current --label" },
        { page: "shortcuts", label: "settings.shortcuts", icon: "󰌌" },
        { entry: "setup.keyboard.inputs" },
        { entry: "setup.keyboard.input-methods" },
        { entry: "setup.keyboard.keybindings" },
        { entry: "setup.config.xcompose" },
        { entry: "setup.input" }
      ] },
      { label: "settings.touch", rows: [
        { toggle: ["trigger.hardware.touchscreen-on", "trigger.hardware.touchscreen-off"], label: "settings.touchscreen" },
        { toggle: ["trigger.hardware.touchpad-on", "trigger.hardware.touchpad-off"], label: "settings.touchpad" },
        { entry: "trigger.hardware.touchpad-haptics" }
      ] }
    ]
  },
  {
    id: "notifications",
    label: "settings.notifications",
    icon: "󰂚",
    startsGroup: true,
    groups: [
      { label: "", rows: [
        { toggle: ["trigger.toggle.notifications-stack", "trigger.toggle.notifications-one"], label: "settings.stackNotifications" },
        { toggle: ["trigger.toggle.notifications-off", "trigger.toggle.notifications-on"], label: "settings.focus" }
      ] }
    ]
  },
  {
    id: "security",
    label: "settings.security",
    iconEntry: "setup.security",
    startsGroup: true,
    groups: [
      { label: "settings.signIn", rows: [
        // atomOS: the password changes here, not with passwd in a terminal
        // (PasswordPage.qml); the storage is not encrypted, so no drive one.
        { page: "password", label: "settings.password", icon: "\uf084" },
        { entry: "setup.security.fingerprint" },
        { entry: "setup.security.fido2" },
        { entry: "setup.security.passwordless-sudo" }
      ] },
      { label: "settings.remoteAccess", rows: [
        { entry: "setup.security.sshd" },
        { entry: "setup.security.ssh-agent" },
        { entry: "setup.security.sudoless-docker" }
      ] }
      // atomOS: Debug (Crash Capture) is in Developers ONLY!!.
    ]
  },
  {
    id: "apps",
    label: "settings.apps",
    iconEntry: "install",
    startsGroup: true,
    groups: [
      { label: "settings.defaultApps", rows: [
        { entry: "setup.default.browser" },
        { entry: "setup.default.terminal" },
        { entry: "setup.default.editor" },
        { entry: "setup.default.dictation" }
      ] },
      { label: "", rows: [
        { entry: "install" },
        { entry: "remove" },
        { entry: "setup.plugin" },
        // atomOS: apps taken out of view, to show again (HiddenAppsPage.qml).
        { page: "hiddenapps", label: "atom.hiddenApps", icon: "󰈉" }
      ] }
    ]
  },
  {
    id: "update",
    label: "settings.softwareUpdate",
    iconEntry: "update",
    // atomOS: the system's card, where the update stands, its progress and
    // one button (SoftwareUpdatePage.qml): one update for everything (atomOS,
    // and orchard's packages with it), installed by atomos-update.service.
    page: "softwareupdate",
    groups: [
      { label: "", rows: [
        // atomOS has one update channel, main: nothing to choose here.
        // Troubleshooting (restarting a process or the hardware, resetting
        // a configuration) is in Developers ONLY!!, Credits in About.
        { entry: "update.kernel" },
        // What the newest release brought, as shown once after the update.
        { run: "/usr/libexec/atomos-whats-new", label: "settings.whatsNew", icon: "󰎔" }
      ] }
    ]
  },
  {
    // atomOS: what only a developer needs, and every option that cannot work
    // on this device, by the section it came from (SettingsModel.developerGroups):
    // greyed out where it was, it would only be in the way there.
    id: "developers",
    startsGroup: true,
    label: "settings.developers",
    icon: "󰅩",
    developer: true,
    groups: [
      { label: "settings.devSetup", rows: [
        { entry: "setup.config" },
        // atomOS Setup is no longer in the App Library: it opens from here.
        { run: "/usr/libexec/atomos-setup", label: "settings.runSetup", icon: "󰒓" }
      ] },
      { label: "settings.devGraphics", rows: [
        // What draws the desktop, web pages and app windows: the GPU or the
        // processor (login-session reads ~/.config/atomos/gpu.conf). On the
        // PowerVR GPU, web pages and app windows draw on the processor by
        // default, which keeps lines from showing next to letters.
        { page: "rendering", label: "settings.rendering", icon: "󰢮" }
      ] },
      // atomOS: everything for putting a problem right, from Software
      // Update and Security: restarting a process or the hardware, resetting
      // a configuration, capturing crashes, and errors in full (Verbose
      // Errors: an error says what happened in a sentence; on, the system's
      // own words come under it).
      { label: "settings.troubleshoot", rows: [
        { entry: "update.process" },
        { entry: "update.config" },
        { entry: "update.hardware" }
      ] },
      { label: "settings.debug", rows: [
        { toggle: ["trigger.toggle.verbose-errors-on", "trigger.toggle.verbose-errors-off"], label: "settings.verboseErrors" },
        { toggle: ["trigger.toggle.crash-capture-on", "trigger.toggle.crash-capture-off"], label: "settings.crashCapture" }
      ] },
      { label: "settings.advanced", rows: [
        { entry: "setup.direct-boot" },
        { entry: "setup.reset" }
      ] }
    ]
  },
  {
    id: "about",
    startsGroup: true,
    label: "settings.about",
    iconEntry: "system.about",
    groups: [
      { label: "", rows: [
        { entry: "system.about" },
        // atomOS: everyone whose work atomOS is made of, with their licences
        // (CreditsPage.qml reads /usr/share/atomos/credits.json).
        { page: "credits", label: "settings.credits", icon: "\uf004" }
      ] }
    ],
    page: "about"
  }
]

// Menu entries that live elsewhere in the touch shell, so Settings does not
// place them: what you do now (launcher Actions), ending the session
// (launcher), apps, and the menu's own sections whose children are placed.
var ELSEWHERE = [
  "apps", "agent", "trigger", "system", "setup", "appearance", "update", "update.password",
  // atomOS: Update atomOS brings orchard's firmware with it; Software
  // Update's own page installs it (SoftwareUpdatePage.qml); atomOS has one
  // theme and one icon set, so nothing extra to fetch for either.
  "update.firmware", "update.omarchy", "update.themes", "update.icons",
  "update.password.user", "update.password.drive",
  // atomOS: the look is Neo-Brutalism, light or dark (AppearancePage.qml).
  "appearance.theme", "appearance.background", "appearance.font", "appearance.icons",
  "appearance.unlock", "trigger.toggle.launcher-frosted", "trigger.toggle.launcher-opaque",
  "appearance.branding.screensaver", "appearance.branding.about", "appearance.branding.about.text",
  "appearance.branding.about.image", "appearance.branding.about.default", "appearance.branding.screensaver.text",
  "appearance.branding.screensaver.image", "appearance.branding.screensaver.default",
  // atomOS: the disk speed test never finished on the tablet's storage; the
  // one built-in screen needs no Monitors page.
  "trigger.tests.disk-speedtest", "setup.monitors",
  // atomOS: Night Light is on the Display page (DisplayPage.qml); apps
  // always open full screen; Learn is the Tutorials app.
  "trigger.toggle.maximize-windows-on", "trigger.toggle.maximize-windows-off",
  "trigger.toggle.window-titlebars-on", "trigger.toggle.window-titlebars-off",
  "learn",
  "trigger.toggle.nightlight-on", "trigger.toggle.nightlight-off",
  "setup.default", "setup.keyboard", "setup.security", "setup.network", "appearance.top-bar",
  "appearance.top-bar.indicators", "appearance.windows", "appearance.branding",
  "trigger.toggle", "trigger.hardware", "trigger.tests",
  "trigger.emoji", "trigger.clipboard-history", "trigger.reminder", "trigger.capture",
  "trigger.transcode", "trigger.share", "trigger.activity",
  "trigger.toggle.idle-lock-on", "trigger.toggle.idle-lock-off",
  "system.lock", "system.suspend", "system.hibernate", "system.logout", "system.reboot",
  "system.shutdown", "system.screensaver",
  // The bar stays at the top: a finger pulls the control and notification
  // centers down from it, and a phone's bar is laid out for it.
  "appearance.top-bar.position",
  // Date & Time does what these do.
  "update.timezone", "update.time"
]

// Upstream commands that mention Hyprland but were checked to work under
// labwc: Settings does not dim their rows (SettingsModel.stateScript).
var LABWC_CHECKED = [
  // Bar style, clock format, battery %: the shell's config, through
  // omarchy-shell-config; it reloads Hyprland only for a glassy bar's blur.
  "omarchy-bar"
]

if (typeof module !== "undefined") module.exports = { SECTIONS: SECTIONS, ELSEWHERE: ELSEWHERE, LABWC_CHECKED: LABWC_CHECKED }
