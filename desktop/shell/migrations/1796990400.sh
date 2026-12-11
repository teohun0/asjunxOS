echo "atomOS Hydrogen 1.1.4: screenshots, camera photos and videos in Warehouse's Pholders"

# Pholders (Pictures/Pholders) is where Home + Power's screenshots and
# Camera's photos go from 1.1.4: made, and named the user's Pictures and
# Videos folder unless the user chose their own (atomos-warehouse --prepare).
if [[ -x /usr/libexec/atomos-warehouse ]]; then
  /usr/libexec/atomos-warehouse --prepare || true
fi

# What atomOS itself saved before goes there too: 1.1.3's screenshots
# (Pictures/Screenshots) and Camera's photos (Pictures). Only files named
# as atomOS names them; nothing is overwritten.
pictures="$HOME/Pictures"
if [[ -d $pictures/Pholders ]]; then
  shopt -s nullglob
  for file in "$pictures"/Screenshots/screenshot-*.png "$pictures"/Photo\ *.jpg; do
    mv -n -- "$file" "$pictures/Pholders/" 2>/dev/null || true
  done
  rmdir "$pictures/Screenshots" 2>/dev/null || true
fi
