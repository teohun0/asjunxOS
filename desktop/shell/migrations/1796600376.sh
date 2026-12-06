echo "atomOS: a keyboard button in the top bar"

# The on-screen keyboard's button goes into the top bar, after the system
# stats, on a bar laid out as atomOS's (the App Library on the left).
shell_json="$HOME/.config/omarchy-ipad/shell.json"
[[ -f $shell_json ]] || exit 0
python3 - "$shell_json" <<'PY' || true
import json, os, sys
path = sys.argv[1]
data = json.load(open(path))
layout = data.get("bar", {}).get("layout", {})
left = [e.get("id") for e in layout.get("left", [])]
right = layout.get("right", [])
if left[:1] == ["atom.applibrary"] and not any(e.get("id") == "ipadlinux.keyboard" for e in right):
    at = next((i + 1 for i, e in enumerate(right) if e.get("id") == "atom.stats"), 0)
    right.insert(at, {"id": "ipadlinux.keyboard"})
    with open(path + ".new", "w") as f:
        f.write(json.dumps(data, indent=2) + "\n")
    os.replace(path + ".new", path)
PY
