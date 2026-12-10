// atomOS: where each widget sits on the home screen, placed freely. A placed
// widget keeps where it was put as a share of the room there is ("x" and "y"
// in widgets.json, 0 at the left or top edge, 1 at the right or bottom), so
// it stays in its corner when the iPad turns. One not yet put anywhere (just
// added, or from before 1.1.2) takes the first free spot, reading left to
// right, top to bottom.
//
//   layout(items, width, height, unit, gap) -> [{ x, y, w, h }], one per item
//   share(x, y, w, h, width, height)        -> { x, y } as stored
//   size(name, unit, gap)                   -> { w, h } of "small" or "medium"

function size(name, unit, gap) {
  return { w: name === "medium" ? unit * 2 + gap : unit, h: unit }
}

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function isShare(v) { return typeof v === "number" && isFinite(v) && v >= 0 && v <= 1 }

function overlaps(a, b, gap) {
  return a.x < b.x + b.w + gap && b.x < a.x + a.w + gap && a.y < b.y + b.h + gap && b.y < a.y + a.h + gap
}

// The first spot, on a half-widget grid, where a w x h widget overlaps none of TAKEN.
function freeSpot(w, h, width, height, taken, unit, gap) {
  var step = Math.max(4, Math.round((unit + gap) / 2))
  for (var y = 0; y + h <= Math.max(h, height); y += step) {
    for (var x = 0; x + w <= Math.max(w, width); x += step) {
      var spot = { x: x, y: y, w: w, h: h }
      var clear = true
      for (var i = 0; i < taken.length && clear; i++) if (overlaps(spot, taken[i], gap)) clear = false
      if (clear) return spot
    }
  }
  return { x: 0, y: 0, w: w, h: h }
}

function layout(items, width, height, unit, gap) {
  var out = new Array(items.length)
  var taken = []
  // Put widgets first, where they were put; then the rest in free spots.
  for (var i = 0; i < items.length; i++) {
    var item = items[i] || {}
    var s = size(item.size, unit, gap)
    if (isShare(item.x) && isShare(item.y)) {
      out[i] = { x: Math.round(item.x * Math.max(0, width - s.w)), y: Math.round(item.y * Math.max(0, height - s.h)), w: s.w, h: s.h }
      taken.push(out[i])
    }
  }
  for (var j = 0; j < items.length; j++) {
    if (out[j]) continue
    var t = size((items[j] || {}).size, unit, gap)
    out[j] = freeSpot(t.w, t.h, width, height, taken, unit, gap)
    taken.push(out[j])
  }
  return out
}

// Where a widget let go at X, Y is kept: snapped to 4 points, inside the room.
function share(x, y, w, h, width, height) {
  var roomX = Math.max(0, width - w), roomY = Math.max(0, height - h)
  var sx = clamp(Math.round(x / 4) * 4, 0, roomX), sy = clamp(Math.round(y / 4) * 4, 0, roomY)
  return { x: roomX > 0 ? Math.round(sx / roomX * 10000) / 10000 : 0, y: roomY > 0 ? Math.round(sy / roomY * 10000) / 10000 : 0 }
}

if (typeof module !== "undefined") module.exports = { layout: layout, share: share, size: size, freeSpot: freeSpot }
