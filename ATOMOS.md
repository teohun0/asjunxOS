# atomOS Hydrogen

atomOS (codename Hydrogen) is a remix of [Omarchy A](https://github.com/OrchardLinux/omarchy-a) for the iPad Pro 12.9-inch (2nd generation, A10X). Everything that already works on that iPad in Omarchy A is kept: touch, Wi-Fi, Bluetooth, sound, rotation, the touch keyboard, the PIN lock and the power button. atomOS adds these and changes the look:

- **Website wallpaper.** Any web page can be the home-screen wallpaper. By default it shows a still of the page, refreshed every 30 seconds, which costs almost no CPU. Turn on "Keep the page moving" to have animations play, which uses more CPU and battery. If the page can't load (no network, wrong address), the theme's wallpaper shows instead, and the page is tried again every 30 seconds and whenever the network comes back.
- **Website lock screen.** A second web page, or the same one, sits behind the lock screen's clock and PIN pad. It is refreshed once a second while the lock is showing.
- **Split View and window gestures (three fingers).** Swipe left or right to give the window that half of the screen, up to maximise it (or back), down for the overview of open windows. Turn off with `splitview = off` in `~/.config/asjunx/gestures.conf`.
- **Swipe back.** Swipe in from the left or right edge to go back (it sends Alt+Left, which browsers, file managers and most apps understand). Turn it off with `backswipe = off` in `~/.config/asjunx/gestures.conf`.
- **Keyboard that stays.** Once the on-screen keyboard opens, it stays until you put it away (bar button or swipe) or type on a physical keyboard. For the old behaviour, where it closes when no text field has focus, put `autohide = true` in `~/.config/asjunx/keyboard.conf`.
- **Look.** Neo-Brutalism, light or dark: hard black outlines, yellow, red-orange, IBM Plex Sans in the shell and in every app (IBM Plex Serif for serif, JetBrains Mono only in the terminal), and Google's Material Symbols as the app icons. Themes, backgrounds, icon sets and fonts are not changed from Settings.

To change the websites, open the **Wallpaper Websites** app. The addresses are saved in `~/.config/asjunx/web.conf` and take effect as soon as you tap Save. Both default to `https://asjunx.vercel.app/pcwallpaper.html`.

## What to expect on the A10X

Orchard draws the desktop on the A10X's GPU (PowerVR, through Zink; [Does my device work?](https://github.com/OrchardLinux/orchard/blob/main/docs/compatibility.md)). Web pages (the Browser, the web apps and the wallpaper) are drawn on the processor and shown by the GPU, because the PowerVR driver garbles the small glyph uploads text needs into lines across letters; Settings › Developers ONLY!! › Rendering chooses the GPU or the processor for the desktop, web pages and app windows (from the next start). The wallpaper follows that choice with `gpu = auto` under `[engine]` in `web.conf`, and draws on the CPU when the session falls back to a software desktop (`on` or `off` forces it).

- The lock-screen page updates once a second. Raise `fps` under `[lock]` in `web.conf` (up to 4) for smoother motion, at the cost of battery.
- Low Power Mode (Settings › Battery) shows the theme's own wallpaper instead of the pages.

The lock screen shows a snapshot of the page, so the page can't be tapped there. Taps on the home-screen page go to the desktop, not the page.

## Using atomOS

- **Home**: press Home, swipe up from the bottom edge, swipe up with three fingers, or press Super. Open apps go down to the dock and the App Library shows; on the home screen it puts the App Library away. Home pressed twice is the overview of every window.
- **The dock** stays at the bottom. The grid button opens the App Library; tap an app to open it, tap the one in front to send it down, tap one that's down to bring it back. Hold an app for a close badge, which quits it.
- **Apps open full screen**, with no title bar of their own. The top bar holds the controls of the app in front: send it to the dock, left half, right half, full screen or a window, close.
- **The top bar**: the window's controls on the left (on the home screen, "Home" opens a menu: Add Widgets, Change Wallpaper, and how often the website wallpaper is taken again), the date and time in the middle (the short date when the tablet is upright), then processor, GPU, memory, battery and the status icons on the right. Upright, the stats show their symbols only; tap one to open Performance.
- **Setup** (welcome, language, Wi-Fi, an update check, light or dark, text size, home screen, gestures) shows once after an update or a fresh install; open it again from Settings › Developers ONLY!! ("atomOS Setup"). It cannot go on without a network, and the update check must finish. Closed before the end, it leaves a notification that continues where you left off. The gesture clips are recorded on atomOS itself in atomos-lab (`tools/make-gesture-clips`).
- **Installing apps**: App Store (in the dock) installs Linux apps from Arch Linux ARM, built for the iPad's chip. iPad apps don't run on Linux. Installing asks for the password and brings the system up to date at the same time, as Arch requires.
- **Built in**: Warehouse (Folio, the file manager, under atomOS's name: it opens on Pictures, where screenshots, in Pictures/Screenshots, and Camera's photos are kept), Browser (Firefox), Calendar (Google Calendar), Apple Music, App Store, Invoke (the terminal), Calculator, Camera, Performance, Windows Apps, Settings, Wallpaper Websites. Calendar and Apple Music are their websites in windows of their own that stay signed in. Apple Music's web player needs Google's Widevine for full songs, which has no build for Linux on ARM, so expect 30-second previews. Camera is Orchard's (a tap focuses there, with the exposure beside it: desktop/camera has the change for upstream).
- **Icons** are Google's Material Symbols, drawn in the theme's colours. The Material Symbols font and atomOS's app icons ship with the system (`/usr/share/fonts/atomos`, `/usr/share/atomos/icons`, and atomOS's own apps' icons in hicolor), so nothing shows as a word or without its icon. Settings › About › Credits lists every font, icon set, wallpaper and project atomOS uses, with its licence; a tap on atomOS opens atomProjects' page.
- **Updates**: Settings › Software Update checks, downloads and installs, as root in the background (atomos-update.service): no terminal, apps stay open, no restart. An update is named as its GitHub release is ("atomOS Hydrogen 1.1.2"), never by a build number (About shows the exact build). A bar shows the download, a tick that it has downloaded, a bar the install. It downloads at any charge and installs only above 20 % battery, or above 10 % while charging: below that, the downloaded update waits and installs by itself once the battery is above it. The tablet neither sleeps nor shuts down while it installs. A failure is said in a sentence; Developers ONLY!! › Verbose Errors adds pacman's own words. Once an update is in use, What's New introduces what the release brought (again from Settings › Software Update › What's New).
- **Battery**: Settings › Battery (or tap the battery in Control Center): charge, power in and out, maximum capacity, Low Power Mode, and the USB connection (Charging Only, or Charging and File Transfer, which every start begins in). At 5 % or less the iPad goes into **CryoPreserve** (`atomos-cryo`) until it is above 10 %: the lowest brightness, Wi-Fi and Bluetooth off, Low Power Mode on, the apps paused (their scopes frozen), and a snowflake with "Charge this iPad above 10% to disable CryoPreserve mode" over everything, taking no touch or key. Above 10 % everything comes back as it was. `atomos-battery-report` says where the battery went (how long it slept, what kept it awake or woke it).
- **Widgets**: hold the Home Screen or Notification Center for the widget library ([docs/widgets.md](docs/widgets.md) for apps that add their own). On the home screen, hold a widget until they wobble and drag it anywhere: it stays where it is let go. Hold an app for Remove from View; Settings › Apps › Hidden Apps shows it again.
- **Tutorials**: a lesson at a time, each with a live preview (the gesture clips, or drawn as it plays), and Read more kept on the iPad (`/usr/share/atomos/tutorials`), so it opens without a network.
- **Apps open** with a pop-up from their icon in the dock or the App Library.
- **Wi-Fi** keeps its connection while locked: Wi-Fi power saving and random-address scans are off (`/etc/NetworkManager/conf.d/61-atomos-wifi.conf`), and the Wi-Fi saver rests the radio only after 90 seconds with no network and none being joined.
- **Display**: Text Size, Auto-Lock, refresh rate (30, 60 or 120 Hz, as the screen offers), Night Light, brightness, the language and the screen saver.
- **The top bar's GPU figure** comes from the GPU itself, the device behind its render node (`atomos-gpu-source`): how busy it says it is, or, on the A10X, the share of time it was awake (runtime PM). Widgets on the Home Screen read the same figures.
- **Diagnosing**: `/usr/libexec/atomos-diagnose` reports what the tablet says about its battery, GPU, memory, rotation and web rendering (`atomos-diagnose memory`, `rotation --watch 60`, ...); [docs/qa-1.1.3.md](docs/qa-1.1.3.md) is the QA brief for Claude Code on the iPad.
- **Performance** shows the processor, GPU, memory, network and battery on one large graph for the last two minutes (show or hide each to compare; touch the graph to read every line at that moment) and the activities using them. One using more than half of a component is flagged; a background activity (a service or the system) using more than 40 % and more at each look is named in a notification with what it is for (`atomos-performance --watch`).
- **Developers ONLY!!** in Settings holds Config, atomOS Setup, Direct Boot and Reset, Rendering (the GPU or the processor for the desktop, web pages and app windows, and whole-glyph shell text), troubleshooting (restart a process or the hardware, reset a configuration), Crash Capture, Verbose Errors, and every option that cannot work on this device, by the section it would be in.
- **Keyboard**: every key has an outline; Settings › Keyboard › Keyboard Languages downloads Chinese (pinyin) and Tamil (phonetic) through fcitx5.
- **Windows Apps** opens Windows programs through Wine, downloaded the first time from atomOS's own channel (`wine-wow64-fex`, built by `.github/workflows/windows-support.yml` until OrchardLinux/packages has it): ARM64 and 32-bit x86 programs (through FEX); 64-bit x86 programs need a 4K-page kernel and do not run on the iPad (desktop/wine).
- **The website wallpaper** rests while an app or the App Library covers the home screen: no frames are taken (still mode) and the page is put away (live mode).

## What changed from Omarchy A

| File | Change |
|---|---|
| `system/overlay/usr/libexec/asjunx-web` | New. Draws the website wallpaper, renders the lock page's frames, and is the Wallpaper Websites app. |
| `system/overlay/usr/share/asjunx/web.conf` | New. Default addresses and settings. |
| `system/overlay/usr/share/applications/os.asjunx.web.settings.desktop` | New. The Wallpaper Websites app in the launcher. |
| `desktop/shell/default/labwc/autostart` | Starts `asjunx-web` with the session and restarts it if it stops. Sets the shell font. |
| `desktop/shell/shell/plugins/lock/LockView.qml` | Shows the lock page's frames over the theme wallpaper, with a lighter scrim. |
| `desktop/shell/shell/services/BackgroundIntro.qml` | Startup and theme-switch covers don't wait for Omarchy's own wallpaper layer while the website is showing. |
| `desktop/shell/shell/Commons/Style.qml` | The shell font can be set with `OMARCHY_SHELL_FONT`. |
| `desktop/asjunx-theme/` | New. The asjunx theme and its fallback wallpaper. |
| `desktop/install-tree`, `desktop/configuration/first-theme` | Install the asjunx theme and make it the first theme. |
| `desktop/shell/config/omarchy/shell.json` | The clock shows the date. |
| `system/packages.txt` | Adds WebKitGTK 6, gtk4-layer-shell, PyGObject and IBM Plex. |
| `system/assemble-rootfs` | Lists atomOS's update channel above [orchard], so updates bring atomOS, never Omarchy A's desktop. Hostname `asjunx-ipad`. |
| `system/overlay/etc/os-release`, `release/manifests.py`, `tools/build.py` | Named atomOS Hydrogen. |
| `system/overlay/usr/libexec/asjunx-backswipe` | New. The edge swipe that goes back. |
| `desktop/shell/bin/omarchy-keyboard` | The keyboard stays open until put away (`sticky`). |
| `desktop/asjunx-dark-theme/` | New. The asjunx dark theme. |
| `desktop/shell/bin/omarchy-channel` | atomOS has one channel, main; the old names `nightly` and `stable` lead to it. |
| `tests/` | Three expectations updated for the above. |

Every other file is Omarchy A as of commit `83b0c545`.

## Build

Building needs a **native ARM64 Linux machine with Podman**, like Omarchy A itself (see [BUILD.md](BUILD.md)). An Intel or AMD PC can't build the image directly. The easy way is GitHub Actions, which has free ARM64 runners for public repositories:

1. Create a public GitHub repository and push this folder to it.
2. In the repository, open **Actions → build → Run workflow**. A manual run builds the release and keeps it as a workflow artifact (it doesn't publish anything).
3. Download the artifact when the run finishes.

On an ARM64 Linux machine you can instead install [orchard](https://github.com/OrchardLinux/tools) and run `orchard build` here; the release lands in `out/releases/`.

## Test on a PC, without the iPad (atomos-lab)

`tools/atomos-lab` runs the real atomOS release in a window on a Windows 11 laptop. QEMU translates its ARM programs, and the desktop (shell, launcher, lock screen, website wallpaper, themes) is the iPad's own.

**Once, on Windows:** open PowerShell as administrator, run `wsl --install -d Ubuntu`, restart, and create the Ubuntu user it asks for.

**Once, in Ubuntu:**
```
curl -fsSL https://raw.githubusercontent.com/teohun0/asjunxOS/main/tools/atomos-lab -o atomos-lab
chmod +x atomos-lab && sudo mv atomos-lab /usr/local/bin/
atomos-lab setup
atomos-lab download
```

**Each time:** `atomos-lab start` opens atomOS in a window. Give it about a minute; closing the window stops it.

| Command | What it does |
|---|---|
| `atomos-lab start --portrait` | iPad held upright (`--landscape` is the default; `--size 1366x1024` for any size) |
| `atomos-lab update` | installs the newest atomOS desktop from the update channel, like Update on the iPad, to try a change before it reaches the iPad |
| `atomos-lab shot` | saves a screenshot to Windows' Pictures folder |
| `atomos-lab shell` | a root terminal inside atomOS |
| `atomos-lab stop` | stops it |
| `atomos-lab reset` | throws away everything done in the lab (a fresh install) |
| `atomos-lab download v0.4.10.3` | a particular release (newest without a version) |

It needs about 6 GB free. What differs from the iPad:

- It's slower, because every ARM instruction is translated.
- The mouse stands in for touch, so use the gesture shortcuts: Super+Shift+Left/Right for Split View, Super+M to maximise, Super+Tab for the overview.
- There's no GPU, battery, Wi-Fi or Bluetooth hardware.
- The lock-screen PIN is `123456`.

## Security

Reviewed against Jun's red+blue security playbook (December 2026):

- **SSH** is keys only (no passwords, no root login), and atomOS limits it to the USB cable (`172.16.42.1`): nothing on a Wi-Fi network can reach it.
- **Website wallpaper and lock pages** run in WebKit's sandbox with an ephemeral session: no cookies, logins or cache are kept, so the lock screen can never show a signed-in page. They can't open windows, dialogs or downloads, and they're muted.
- **sudo** asks for the password (only the time-zone change doesn't).
- **Updates are not signed** (as with Orchard's own packages): pacman trusts what GitHub serves over HTTPS. Whoever can push to `teohun0/asjunxOS` can change what every atomOS iPad installs, so that GitHub account must have two-factor authentication, and `main` should be protected.
- The tablet user can read input devices (needed for the gestures and the mute switch); a program running as that user could read a Bluetooth or USB keyboard.

## Updates

atomOS updates from one channel, **main**: every change pushed to this repository's `main` is built and published in the `pacman-nightly` release, and **Update** in the Omarchy menu (or `omarchy-update` in a terminal) installs it. Images released after December 5, 2026 are set up for this. An iPad installed from 0.4.10.1 or 0.4.10.2 needs this once, in a terminal:

```
sudo sed -i -e '/^IgnorePkg = omarchy-a$/d' -e '/^\[orchard\]$/i [omarchy-a-nightly]\nSigLevel = Optional TrustAll\nServer = https://github.com/teohun0/asjunxOS/releases/download/pacman-nightly\n' /etc/pacman.conf
omarchy-update
```

There is no other channel to choose: Settings has no channel switch, and a tablet that was on the releases-only channel moves to main with its next update. `omarchy-channel` (with `nightly` or `stable`, the old names, too) only lists main again.

## Back to iPadOS

atomOS only starts when you launch it from a computer (DFU mode, then `orchard launch`). Restart the iPad normally, or hold Home and the top button until the Apple logo, and iPadOS starts as before. atomOS stays installed beside it.

## Install

You need a Linux or Mac computer (palera1n and Orchard don't run on Windows; an Ubuntu live USB works) and a USB-A to Lightning cable. Back up the iPad first.

1. Install the `orchard` command:
   `curl -fsSL https://raw.githubusercontent.com/OrchardLinux/tools/main/install.sh | sh`
2. Put the iPad in DFU mode.
3. Run `orchard install path/to/release/index.toml` and follow its questions. It keeps iPadOS and puts atomOS beside it.
4. To start atomOS later: DFU mode, then `orchard launch`.

Known A10X issues upstream, as of December 2026: `orchard launch` fails on A10X boards until the bootloader gains storage support ([orchard#553](https://github.com/OrchardLinux/orchard/issues/553)), and the J120 needs its own m1n1 build ([orchard#205](https://github.com/OrchardLinux/orchard/pull/205)). Check those before installing.

## Not tested on hardware

`asjunx-web` and the lock-screen frame logic were run and checked on a desktop Wayland compositor (labwc), and Omarchy A's own test suite passes with these changes. None of it has run on an iPad yet. If something misbehaves, the helper's log is in `$XDG_RUNTIME_DIR/asjunx-web.log`. To turn the websites off, set `enabled = false` in `~/.config/asjunx/web.conf` or use the switches in the Wallpaper Websites app.
