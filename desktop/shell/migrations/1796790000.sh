echo "atomOS Hydrogen 1.1: Invoke by name everywhere, and the new setup once"

# The terminal's own window title said Foot: it is Invoke. Only the stock
# line changes; a title of the person's own stays.
foot_ini="$HOME/.config/foot/foot.ini"
if [[ -f $foot_ini ]] && grep -qx 'title=Foot' "$foot_ini"; then
  sed -i 's/^title=Foot$/title=Invoke/' "$foot_ini"
fi

# Setup shows once more: Wi-Fi, the update check, text sizes shown as the
# system looks and the gestures are new in it.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/atomos/setup-done" \
      "${XDG_STATE_HOME:-$HOME/.local/state}/atomos/setup-page"
