.pragma library

// Omaracle's OrbArt, HAL 9000 variant: a big camera eye instead of the
// shaded sphere. A dark housing disc with a bright metal rim, a large
// glowing lens with a black pupil and a pale specular highlight,
// with the same listening ripples, speaking pulses and working arc as the
// original. Same draw(cols, orb, ramp, dot) contract, same helpers.
// Lens, housing and rim use a fixed monochrome palette (ramp is still the
// fallback for anything the eye does not claim), so the eye matches a
// black-and-white theme: white-hot lens core shading to grey at its edge.

var BANDS = 5
var REACH = 0.9
var CORE = 0.8
var SHELL = 0.18
var SPINNER = 0.92
var RING = 0.5
var HAZE = 0.1
var HALO = 5
var TAU = Math.PI * 2
var TAIL = TAU * 0.7
var BAYER = [0, 2, 3, 1]

function clamp(v, low, high) { return v < low ? low : v > high ? high : v }

function gradient(ramp, at) {
  var scaled = clamp(at, 0, 1) * (ramp.length - 1)
  var i = Math.min(Math.floor(scaled), ramp.length - 2)
  var f = scaled - i, a = ramp[i], b = ramp[i + 1]
  return [a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f]
}

function mixc(a, b, t) {
  t = clamp(t, 0, 1)
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]
}

function scalec(c, f) {
  return [clamp(c[0] * f, 0, 255), clamp(c[1] * f, 0, 255), clamp(c[2] * f, 0, 255)]
}

// HAL lens, centre to edge: white-hot core shading down to a clear grey rim.
var LENS = [[255, 255, 255], [214, 214, 220], [168, 168, 175], [112, 112, 118]]

function lensColor(t, bright) {
  var stops = [0, 0.38, 0.72, 1]
  var i = 0
  while (i < stops.length - 2 && t > stops[i + 1]) i++
  var c = mixc(LENS[i], LENS[i + 1], (t - stops[i]) / (stops[i + 1] - stops[i]))
  return scalec(c, bright)
}

// Calls dot(x, y, color) for each lit dot of a grid 2 * cols dots wide. `block` runs from 0 (░) to 3 (█).
function draw(cols, orb, ramp, dot) {
  function cell(x, y, block, level, color) {
    var c = color || gradient(ramp, level)
    for (var d = 0; d < 4; d++) if (BAYER[d] <= block) dot(x * 2 + d % 2, y * 2 + (d >> 1), c)
  }
  var outer = (cols / 2 - 0.5) * REACH * orb.scale
  var core = outer * CORE * (1 + 0.035 * orb.swell)
  var edge = core
  var spin = orb.turn * TAU
  // The eye itself: a lens taking up the middle of the housing, pupil inside it.
  var lensR = core * 0.58
  var pupilR = lensR * (0.24 + 0.10 * orb.loud + 0.08 * orb.swell)
  // Lens brightness: dim grey at rest, white-hot while listening, breathing while working.
  var lensBright = orb.listening ? 0.95 + 0.45 * orb.loud
    : orb.working ? 0.85 + 0.30 * (0.5 + 0.5 * Math.sin(orb.drift * 2))
    : 0.70 + 0.22 * orb.fill + 0.25 * orb.swell
  var ringBright = 0.70 + 0.20 * orb.loud + 0.15 * orb.fill
  var houseBright = 0.80 + 0.30 * orb.fill
  for (var y = 0; y < cols; y++) {
    for (var x = 0; x < cols; x++) {
      var px = x + 0.5 - cols / 2, py = y + 0.5 - cols / 2
      var d = Math.sqrt(px * px + py * py)
      if (d > outer + 0.5) continue
      var angle = Math.atan2(py, px)
      var level = 0, block = -1, col = null
      if (d < pupilR) {
        // Black pupil at the very centre of the lens.
        level = 1
        block = 3
        col = [5, 5, 5]
      } else if (d < lensR) {
        // Lens: brightest just outside the pupil, shading to grey at its edge.
        var t = d / lensR
        col = lensColor(t, lensBright)
        // Small specular highlight, upper left, as on the film prop's lens.
        var hx = px + lensR * 0.42, hy = py + lensR * 0.42
        var glow = Math.exp(-(hx * hx + hy * hy) / Math.max(0.01, lensR * lensR * 0.10))
        var hl = glow * 0.22 * lensBright
        col = [clamp(col[0] + 255 * hl, 0, 255), clamp(col[1] + 255 * hl, 0, 255), clamp(col[2] + 255 * hl, 0, 255)]
        level = clamp(lensBright, 0, 1)
        block = 3
      } else if (d < core) {
        // Dark housing between lens and rim, a touch lighter nearer the lens.
        var ht = (d - lensR) / Math.max(0.01, core - lensR)
        col = scalec(mixc([42, 42, 44], [20, 20, 21], ht), houseBright)
        level = 0.14 + 0.05 * orb.fill
        block = 3
      }
      // Crisp bright bezel where the lens meets the housing.
      var bezel = 1 - Math.abs(d - lensR) / 0.55
      if (bezel > 0.25 && d >= pupilR) {
        level = Math.max(level, bezel * lensBright)
        block = 3
        col = scalec([238, 238, 242], lensBright)
      }
      // Bright metal rim around the whole eye.
      var rim = 1 - Math.abs(d - core) / 1.05
      if (rim > 0.18 && d > lensR && rim * ringBright > level) {
        level = rim * ringBright
        block = 3
        col = scalec(mixc([105, 105, 112], [232, 232, 238], rim), ringBright)
      }
      // Soft pale halo outside the rim while glowing.
      if (d >= edge && orb.glow > HAZE && (x + y) % 2 === 0) {
        var haze = (orb.glow - HAZE) * (1 - (d - edge) / (HALO * RING))
        if (haze > level) { level = haze; block = 0; col = scalec([225, 225, 230], haze * 2.0) }
      }
      // Expanding rings while listening, in the housing zone outside the rim.
      if (orb.listening) {
        for (var k = 0; k < 2; k++) {
          var p = (orb.ripple + k * 0.5) % 1
          var wave = (1 - Math.abs(d - (outer - (outer - core) * p)) / RING) * 6.75 * p * p * (1 - p) * (0.25 + 0.55 * orb.loud)
          if (wave > level) { level = wave; block = -1; col = scalec([230, 230, 235], clamp(wave, 0, 1)) }
        }
      }
      // Speaking beat pulses.
      for (var i = 0; i < orb.pulses.length; i++) {
        var q = orb.pulses[i]
        var pulse = (1 - Math.abs(d - (core + (outer - core) * q)) / RING) * 0.8 * (1 - q) * (1 - q)
        if (pulse > level) { level = pulse; block = -1; col = scalec([235, 235, 240], clamp(pulse * 1.4, 0, 1)) }
      }
      // Working: a bright arc segment travelling around the metal rim.
      if (orb.working) {
        var near = 1 - Math.abs(d - core) / 0.7
        var behind = ((spin - angle) % TAU + TAU) % TAU
        if (near > 0 && behind < TAIL && near * (1 - behind / TAIL) > level) {
          level = near * (1 - behind / TAIL)
          block = 3
          col = scalec([245, 245, 250], clamp(level * 1.2, 0, 1))
        }
      }
      if (level <= 0.02) continue
      cell(x, y, block >= 0 ? block : Math.min(3, Math.floor(level * 4)), level, col)
    }
  }
}

// How far the frame around the orb reaches, in cells.
function frameRadius(cols, orb) {
  var outer = (cols / 2 - 0.5) * REACH * orb.scale
  return Math.min(cols / 2, outer * CORE + outer * (1 - CORE) * orb.hollow + 3.5)
}

// Omalauncher's pixelRing: a filled disc with a pixel rim, cell(x, y, color) for each of its cells.
function ring(count, radius, back, rim, cell) {
  var mid = count / 2, shade = Qt.alpha(rim, rim.a * 0.5)
  for (var y = 0; y < count; y++) for (var x = 0; x < count; x++) {
    var d = Math.hypot(x + 0.5 - mid, y + 0.5 - mid)
    if (d >= radius) continue
    cell(x, y, d >= radius - 1 ? rim : d >= radius - 2 && (x + y) % 2 === 0 ? shade : back)
  }
}
