echo "Draw atomOS's icons in the theme's own colors"

# atomOS: app icons are drawn from the icon set's templates when a theme is
# applied, so the Wallpaper Websites template that arrived in an update has
# no drawn icon yet (the launcher showed a broken one), and the atomOS themes
# now name their own second icon color (icon_mark) instead of a borrowed
# violet. Apply an atomOS theme again to pick both up; any other theme only
# has its icons drawn again.
state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name"
theme=$(cat "$state" 2>/dev/null || true)
case $theme in
  atom|atom-dark|swiss|braun|mission|y2k-sony|dark-deco|neo-brutal|asjunx|asjunx-dark)
    [[ $theme == asjunx ]] && theme=atom
    [[ $theme == asjunx-dark ]] && theme=atom-dark
    omarchy-theme-set "$theme" >/dev/null 2>&1 || omarchy-theme-set-icons >/dev/null 2>&1 || true
    ;;
  *)
    omarchy-theme-set-icons >/dev/null 2>&1 || true
    ;;
esac
