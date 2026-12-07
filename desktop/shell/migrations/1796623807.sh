echo "atomOS Hydrogen 1.0.13: the date back in the top bar, no App Library button, Tamil and Chinese text, the wallpaper on the GPU"

state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current"

# The top bar of a bar laid out as atomOS's (the App Library first on the
# left): the App Library button goes, as the dock and a swipe up open it, and
# the date and time come back to the middle, short when the tablet is upright.
shell_json="$HOME/.config/omarchy-ipad/shell.json"
if [[ -f $shell_json ]]; then
  python3 - "$shell_json" <<'PY' || true
import json, os, sys
path = sys.argv[1]
data = json.load(open(path))
layout = data.get("bar", {}).get("layout", {})
left = layout.get("left", [])
if [e.get("id") for e in left][:1] == ["atom.applibrary"]:
    layout["left"] = [e for e in left if e.get("id") != "atom.applibrary"]
    center = layout.get("center", [])
    clocks = ("atom.clock", "omarchy.clock")
    if not any(e.get("id") in clocks for section in layout.values() if isinstance(section, list) for e in section):
        layout["center"] = [{"id": "atom.clock"}] + center
    with open(path + ".new", "w") as f:
        f.write(json.dumps(data, indent=2) + "\n")
    os.replace(path + ".new", path)
PY
fi

# Neo-Brutalism and the Material icons are atomOS's look; one changed since
# 1.0.12 goes back to it (light, or dark for a tablet that was dark).
theme=$(cat "$state/theme.name" 2>/dev/null || true)
case $theme in
  ''|neo-brutal|neo-brutal-dark) ;;
  *)
    mode=$(sed -n 's/^mode *= *"\(.*\)"/\1/p' "$state/theme/colors.toml" 2>/dev/null | head -1)
    target=neo-brutal
    [[ $mode == dark ]] && target=neo-brutal-dark
    omarchy-theme-set "$target" >/dev/null 2>&1 || true
    ;;
esac
icons=$(cat "$state/icons.name" 2>/dev/null || true)
if [[ -n $icons && $icons != material ]]; then
  omarchy-icons-set material >/dev/null 2>&1 || true
fi
# The frosted launcher is no longer offered: the launcher is opaque.
rm -f "$HOME/.local/state/omarchy/toggles/launcher-frosted"

# Tamil and Chinese draw in their own fonts after the Nerd Font, instead of
# boxes: a fonts.conf from before them is replaced (the old one is kept
# beside it).
fc="$HOME/.config/fontconfig/fonts.conf"
if [[ -f $fc ]] && ! grep -q 'Noto Sans Tamil' "$fc"; then
  omarchy-refresh-config fontconfig/fonts.conf >/dev/null 2>&1 || true
  fc-cache >/dev/null 2>&1 || true
fi

# The wallpaper websites draw on the GPU whenever the desktop does. Settings
# saved before wrote the old default (off) into the user's file, which would
# keep them on the CPU: it follows the desktop now.
web="${XDG_CONFIG_HOME:-$HOME/.config}/asjunx/web.conf"
if [[ -f $web ]] && grep -qE '^gpu *= *off *$' "$web"; then
  sed -i -E 's/^gpu *= *off *$/gpu = auto/' "$web"
  /usr/libexec/asjunx-web reload >/dev/null 2>&1 || true
fi
