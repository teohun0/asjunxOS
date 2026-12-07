echo "atomOS 1.0.12: Neo-Brutalism as the one theme, a quieter top bar, setup once more"

state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current"

# The top bar leaves the date and time to the wallpaper: the clock goes from
# the middle of a bar laid out as atomOS's.
shell_json="$HOME/.config/omarchy-ipad/shell.json"
if [[ -f $shell_json ]]; then
  python3 - "$shell_json" <<'PY' || true
import json, os, sys
path = sys.argv[1]
data = json.load(open(path))
layout = data.get("bar", {}).get("layout", {})
if [e.get("id") for e in layout.get("left", [])][:1] == ["atom.applibrary"]:
    layout["center"] = [e for e in layout.get("center", []) if e.get("id") != "omarchy.clock"]
    with open(path + ".new", "w") as f:
        f.write(json.dumps(data, indent=2) + "\n")
    os.replace(path + ".new", path)
PY
fi

# Neo-Brutalism is atomOS's theme: light, or dark for a tablet that was dark.
theme=$(cat "$state/theme.name" 2>/dev/null || true)
case $theme in
  neo-brutal|neo-brutal-dark) ;;
  *)
    mode=$(sed -n 's/^mode *= *"\(.*\)"/\1/p' "$state/theme/colors.toml" 2>/dev/null | head -1)
    target=neo-brutal
    [[ $mode == dark ]] && target=neo-brutal-dark
    omarchy-theme-set "$target" >/dev/null 2>&1 || true
    ;;
esac

# Setup shows once more, for the languages and the light or dark look.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/atomos/setup-done"
