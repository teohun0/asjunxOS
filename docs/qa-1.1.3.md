# atomOS Hydrogen 1.1.3: QA on the iPad, for Claude Code on atomOS

You are Claude Code running **on the iPad itself**, in Invoke (atomOS's
terminal), on Jun's iPad Pro 12.9" (2nd gen, J120, A10X, 4 GB RAM, 16K
pages). atomOS is his Linux OS: an Omarchy A remix on Orchard Linux, ARM64,
PowerVR GPU through Zink, compositor labwc, shell Quickshell (`qs`). Source:
github.com/teohun0/asjunxOS; this brief is `docs/qa-1.1.3.md` there. Jun is
at the iPad and can tap, swipe and rotate it for you; when you need that,
say exactly what to do, then wait for him.

Running on the iPad, commands are local: no `ssh atomos '...'` as in the
1.1.1 QA, which ran from his Windows PC over SSH. Invoke already has the
desktop's environment (`WAYLAND_DISPLAY`), so `grim`, `wlr-randr` and
`qs ipc` work as they are. If Jun runs Claude Code on another machine
instead, prefix each command with `ssh atomos` as in 1.1.1.

## Before anything

1. `pacman -Q omarchy-a` and Settings › About: note the exact build. The
   1.1.3 fixes are on branch `atomos-1.1.3` (pull request "atomOS Hydrogen
   1.1.3"); until it is merged and the iPad has updated, what you see is
   1.1.2's behaviour. Check the old behaviour matches the cause given below,
   then the fix once installed.
2. `/usr/libexec/atomos-diagnose` ships with 1.1.3. Before that, fetch it
   from the branch: `curl -fsSLo ~/atomos-qa/atomos-diagnose
   https://raw.githubusercontent.com/teohun0/asjunxOS/atomos-1.1.3/system/overlay/usr/libexec/atomos-diagnose`
   (and `atomos-gpu-source` beside it), then `python3 ~/atomos-qa/atomos-diagnose`.
3. Work in `~/atomos-qa/`: `shots/` for screenshots, `QA-report.md` for the
   report (what you saw, the cause, the fix tried, the result, the repo file
   that needs the real change), `diagnose-*.txt` for reports
   (`atomos-diagnose --out ~/atomos-qa/diagnose-$(date +%H%M).txt`).
4. Screenshots: `grim ~/atomos-qa/shots/NAME.png`, then Read the PNG. For
   text, crop close: `grim -g "X,Y WxH" FILE`. Hide Invoke first (send it to
   the dock) or ask Jun to, so the shot shows what he sees.

**You use memory too.** Claude Code is a few hundred MB on a 4 GB iPad.
For the memory item, have Jun run `atomos-diagnose memory --out
~/atomos-qa/memory-idle.txt` from a fresh start with Claude Code closed,
then read that file; `atomos-diagnose memory` names your own processes so
you can leave them out of the rest.

## The 1.1.3 list

### 1. The GPU figure shows nothing
Cause (found off the iPad): the top bar, the widgets and Performance looked
at every `/sys/class/drm/card*` entry in turn; simpledrm's connector
(`card0-Unknown-1`) came before the PowerVR's card, its runtime PM is off and
its times never move, so the figure stayed "–". 1.1.3 takes the device
behind the render node (`/usr/libexec/atomos-gpu-source`).
- `ls /sys/class/drm`, `atomos-diagnose gpu`. Expect
  `runtime /sys/devices/.../power` for the GPU, its runtime PM `control
  auto`, and two "GPU busy" readings.
- Ask Jun to open and close the App Library a few times while
  `atomos-diagnose gpu` runs: the reading should rise. Top bar and a GPU
  widget should show a percentage within 6 s.
- If `control` is `on`, or the times do not move, the PowerVR driver keeps
  the GPU awake or does not count: report it (the fix is in Orchard's kernel).

### 2. Can atomOS read the battery?
Orchard lists the J120's battery as working (BQ27540 fuel gauge on UART5 HDQ).
- `atomos-diagnose battery`: every power supply, each value, the VERDICT
  line, and UPower's view. Compare with Settings › Battery and the top bar.
- Ask Jun to plug and unplug the charger: `status` and the charger's
  `online` should follow within a few seconds (`watch -n 2 cat
  /sys/class/power_supply/*/status`).
- If capacity is missing or stuck, check `dmesg | grep -i -E "bq27|hdq|battery"`
  and the driver bound (`atomos-diagnose battery` names it).

### 3. Distortion when the screen turns
Not reproduced off the iPad; find out what it is first.
- Ask Jun to describe and show it; screenshot it in each way up.
- `atomos-diagnose rotation` (accelerometer, mount matrix, iio-sensor-proxy's
  word, the output's mode, transform and scale, the rotation log), then
  `atomos-diagnose rotation --watch 60` while Jun turns the iPad slowly
  through all four ways, five seconds at each.
- Check: does the transform match the way it is held (portrait: the logical
  size 1024 x 1366)? Is the distortion in everything (the output's mode or
  scale), in the shell only, in apps only (they did not resize), or in the
  website wallpaper (`$XDG_RUNTIME_DIR/asjunx-web.log`: it waits for the new
  shape since 1.1.2)?
- 1.1.1's lead for an inverted orientation still applies if the sensor is
  turned: the hwdb override in that brief, with Jun's OK.

### 4. RAM at 75 % while idle
Performance's figure is MemTotal less MemAvailable, the honest one. 1.1.3
removes one waste found in the code: a full-screen clear layer under
atomOS's home layer that never got a touch but kept two or three
screen-sized buffers (about 22 MB each). The rest needs measuring.
- `memory-idle.txt` (above): the top apps by PSS, GPU memory by app (if the
  driver says), shared memory and RAM-backed file systems, zram.
- Usual suspects to confirm or clear: `qs` (the shell), `asjunx-web` and its
  `WebKitWebProcess` (the wallpaper), `labwc`, `atomos-performance --watch`,
  `fcitx5`, files in `/run/user/1000` and `/tmp`.
- Report the five biggest and what each is for, with a fix for each that
  can go.

### 5. Widgets on the Home Screen show "–"
Cause (reproduced in Qt): inside the home screen's window, `stats: stats`
bound WidgetGrid's own `stats` to itself, so no home-screen widget got the
figures; the library's previews and Notification Center's had their own.
Fixed in `atom/HomeWidgets.qml`. Put a processor, GPU and memory widget on
the Home Screen: figures within 6 s.

### 6. Windows Apps: "No repository offers Windows support"
True until now: `wine-wow64-fex` was never built. From 1.1.3 atomOS's CI
builds it (`.github/workflows/windows-support.yml`) and lists it in atomOS's
channel; Download Windows Support brings the databases up to date first.
- `sudo pacman -Sy && pacman -Si wine-wow64-fex` (ask first): listed once the
  workflow has published it.
- Then Download Windows Support, and a small ARM64 and a 32-bit x86 `.exe`.

### 7. Files is now Warehouse
Dock, App Library and top bar say Warehouse; it opens on Pictures. Take a
screenshot (Home + Power) and a photo in Camera: both are there
(Pictures/Screenshots, Pictures).

### 8. Web text broken, and 9. Rendering in Developers ONLY!!
Cause (from the 1.1.1/1.1.2 work): the PowerVR driver garbles the small
glyph uploads text needs. 1.1.0 moved the shell's and GTK apps' text off
that path; web pages stayed on the GPU, and only their text is still broken.
1.1.3 draws web pages on the processor by default on that GPU (Firefox:
software WebRender; WebKit: Skia on the CPU), and Settings › Developers
ONLY!! › Rendering chooses the GPU or the processor for the desktop, web
pages and app windows (`~/.config/atomos/gpu.conf`, from the next start).
- `atomos-diagnose web`: `ATOMOS_WEB_RENDERER=cpu`, and Firefox has it.
  Firefox's `about:support` › Compositing should say WebRender (Software).
- Open a text-heavy page; crop a paragraph close. Then Rendering › Web pages:
  GPU, restart atomOS (ask Jun), the same crop. The difference is the
  evidence; keep both shots.
- Rendering › Desktop: Processor gives the software desktop:
  `journalctl -b -t omarchy-gpu-probe` says it was chosen in Settings.

### 10. Install threshold
Software Update installs above 20 % (10 % while charging). Read the
sentence Software Update shows at a low charge; no need to drain the iPad.

## Rules (as in 1.1.1)
- Ask Jun before: rebooting, restarting the shell or the compositor,
  re-running Setup, installing packages, or editing anything outside
  `~/atomos-qa` and `~/.config`.
- Copy a system file to `<file>.bak` before editing it, and list every change
  in the report so it can be undone.
- Don't commit or push unless Jun asks: real fixes go into the repository
  from the report.
- 4 GB of RAM: no heavy builds on the iPad.
