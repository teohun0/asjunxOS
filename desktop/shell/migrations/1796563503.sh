echo "atomOS: a dock that stays, apps full screen with their controls in a taller top bar, Home and swipe up go home, Material icons"

# The window rules (apps full screen with no title bar), the bottom swipe
# going home and Super going home live in labwc's rc.xml: the package's new
# one replaces the old, which is kept beside it as rc.xml.bak.<time>.
rc="$HOME/.config/labwc/rc.xml"
if [[ -f $rc ]] && ! grep -q '<windowRules>' "$rc"; then
  omarchy-refresh-config labwc/rc.xml >/dev/null 2>&1 || true
  labwc=${LABWC_PID:-$(pgrep -u "$(id -u)" -x labwc | head -1 || true)}
  [[ -z $labwc ]] || kill -HUP "$labwc"
fi

# The Nerd Font comes right after IBM Plex Sans, so the menu's and Settings'
# icons draw as icons.
fc="$HOME/.config/fontconfig/fonts.conf"
if [[ -f $fc ]] && ! grep -q 'Nerd Font Propo' "$fc"; then
  omarchy-refresh-config fontconfig/fonts.conf >/dev/null 2>&1 || true
  fc-cache >/dev/null 2>&1 || true
fi

# The top bar: App Library and the window's controls on the left, the full
# date in the middle, the system stats on the right; and the dock's apps.
# Only a bar still laid out as the package first had it is changed.
shell_json="$HOME/.config/omarchy-ipad/shell.json"
if [[ -f $shell_json ]]; then
  python3 - "$shell_json" "$OMARCHY_PATH/config/omarchy/shell.json" <<'PY' || true
import json, sys
mine_path, package_path = sys.argv[1], sys.argv[2]
mine = json.load(open(mine_path))
package = json.load(open(package_path))
left = [e.get("id") for e in mine.get("bar", {}).get("layout", {}).get("left", [])]
if left == ["omarchy.menu"]:
    mine.setdefault("bar", {})["layout"] = package["bar"]["layout"]
mine.setdefault("atomDock", package.get("atomDock", {}))
with open(mine_path + ".new", "w") as f:
    f.write(json.dumps(mine, indent=2) + "\n")
import os
os.replace(mine_path + ".new", mine_path)
PY
fi

# Google's Material Symbols become the app icons, unless another set was
# chosen on purpose; the theme is drawn again for the taller bar.
state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current"
name=$(cat "$state/icons.name" 2>/dev/null || true)
if [[ -z $name || $name == papercraft ]]; then
  omarchy-icons-set material >/dev/null 2>&1 || true
fi
theme=$(cat "$state/theme.name" 2>/dev/null || true)
[[ -z $theme ]] || omarchy-theme-set "$theme" >/dev/null 2>&1 || omarchy-theme-set-icons >/dev/null 2>&1 || true
