# Widgets for atomOS

atomOS shows widgets on the home screen and in the notification center. A hold
on an empty part of either opens the widget library, which lists atomOS's own
widgets (battery, battery time, processor, GPU, memory, storage) and then
widgets by other developers.

On the home screen a widget goes anywhere: hold it until the widgets wobble,
drag it, and it stays where it is let go (kept as `x` and `y` in
`~/.config/atomos/widgets.json`, shares of the room from 0 to 1, so it keeps
its corner when the iPad turns). A widget without them takes the first free
spot. The notification center lists its widgets in a flow.

## Making one

A widget is a folder with a `widget.json` and a QML file:

```
my-widget/
  widget.json
  Widget.qml
```

```json
{
  "id": "com.example.weather",
  "name": "Weather",
  "description": "Today's weather where you are",
  "author": "Example",
  "sizes": ["small", "medium"],
  "main": "Widget.qml"
}
```

- `id` is yours, reverse-domain; ids starting `atom.` are atomOS's own.
- `sizes`: `small` is a square, `medium` two squares wide (atomOS's own are
  164 × 164 and 344 × 164 points); the library offers the ones listed.
- `main` is a file in the folder (no `/`).

`Widget.qml` is a Quickshell QML item. atomOS sets these properties if the
item declares them:

- `size` (string): `small` or `medium`, as placed.
- `stats` (object): atomOS's system figures, sampled only while the widget is
  in sight: `cpu`, `gpu`, `memUsed`, `memTotal` (GB), `diskFree`,
  `diskTotal` (bytes), `level`, `charging`, `full`, `secondsLeft`,
  `secondsToFull`, `inputWatts`, and the last minute of `cpuHistory` and
  `gpuHistory`.

A signal `held()`, if the item has one, puts the surface into its editing
mode (remove badges); call it from your own long press.

To look like atomOS's own, use `qs.Commons` (`Commons.Color`, `Style`): a
slab with a 3-point outline in `Commons.Color.foreground` and a hard shadow.

## Installing

- A package installs to `/usr/share/atomos/widgets/<folder>`.
- For yourself: `~/.local/share/atomos/widgets/<folder>`.

The library looks again each time it opens. A widget runs inside the shell,
with the shell's rights (as an Omarchy plugin does): install only widgets you
trust.
