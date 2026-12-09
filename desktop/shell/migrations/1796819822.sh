echo "atomOS Hydrogen 1.1.1: icons for the apps 1.1 brought, and Material Symbols drawn as icons in Setup and Performance"

# App icons are drawn into the user's own folder when the icon set is
# applied (omarchy-theme-set-icons), so a tablet updated from before 1.1 had
# none for the apps 1.1 brought (Windows Apps, Performance's own). The set in
# use is drawn again, in the theme's colours.
if command -v omarchy-theme-set-icons >/dev/null 2>&1; then
  omarchy-theme-set-icons >/dev/null 2>&1 || true
fi

# fonts.conf put IBM Plex Sans ahead of any font an app named (its
# sans-serif and serif rules were prepend_first, and fontconfig adds
# sans-serif behind every named family), so Material Symbols' ligatures came
# out as words ("signal_wifi_4_bar") in GTK apps. Those two rules now insert
# Plex just ahead of the generic family. Only atomOS's own rules change; the
# rest of the user's file stays as it is.
fc="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/fonts.conf"
if [[ -f $fc ]] && grep -q 'prepend_first' "$fc"; then
  python3 - "$fc" <<'PY' || true
import os, re, sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
fixed = re.sub(r'(<string>(?:sans-serif|serif)</string>\s*</test>\s*<edit name="family" mode=")prepend_first(")',
               r"\1prepend\2", text)
if fixed != text:
    with open(path + ".new", "w", encoding="utf-8") as f:
        f.write(fixed)
    os.replace(path + ".new", path)
PY
  fc-cache >/dev/null 2>&1 || true
fi
