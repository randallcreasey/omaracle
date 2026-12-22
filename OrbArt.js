.pragma library

// Omaracle's OrbArt, HAL variant: a lens eye instead of the shaded sphere.
// A thin bright housing ring, a dark lens body, and a glowing center lens,
// with the same listening ripples, speaking pulses and working arc as the
// original. Same draw(cols, orb, ramp, dot) contract, same helpers.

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

// Calls dot(x, y, color) for each lit dot of a grid 2 * cols dots wide. `block` runs from 0 (░) to 3 (█).
function draw(cols, orb, ramp, dot) {
  function cell(x, y, block, level) {
    var color = gradient(ramp, level)
    for (var d = 0; d < 4; d++) if (BAYER[d] <= block) dot(x * 2 + d % 2, y * 2 + (d >> 1), color)
  }
  var outer = (cols / 2 - 0.5) * REACH * orb.scale
  var core = outer * CORE * (1 + 0.035 * orb.swell)
  var edge = core
  var spin = orb.turn * TAU
  var lensR = core * 0.22
  // Center lens: visible at rest, brighter while listening, slow pulse while working.
  var lensBase = orb.listening ? 0.72 + 0.28 * orb.loud
    : orb.working ? 0.66 + 0.22 * (0.5 + 0.5 * Math.sin(orb.drift * 2))
    : 0.55 + 0.15 * orb.fill
  // Housing ring: steady, lifts with voice and while active.
  var ringLevel = 0.5 + 0.2 * orb.loud + 0.1 * orb.fill
  for (var y = 0; y < cols; y++) {
    for (var x = 0; x < cols; x++) {
      var px = x + 0.5 - cols / 2, py = y + 0.5 - cols / 2
      var d = Math.sqrt(px * px + py * py)
      if (d > outer + 0.5) continue
      var angle = Math.atan2(py, px)
      var level = 0, block = -1
      if (d < lensR) {
        // Center lens: brightest in the middle, easing toward its edge.
        level = lensBase * (1 - 0.35 * (d / lensR))
      } else if (d < core) {
        // Dark lens housing: just enough to read as a disc.
        level = 0.06 + 0.04 * orb.fill
        block = 0
      }
      // Thin bright housing ring around the lens.
      var rim = 1 - Math.abs(d - core) / 0.7
      if (rim > 0 && rim * ringLevel > level) {
        level = rim * ringLevel
        block = 3
      }
      // Soft halo outside the ring while glowing.
      if (d >= edge && orb.glow > HAZE && (x + y) % 2 === 0) {
        var haze = (orb.glow - HAZE) * (1 - (d - edge) / (HALO * RING))
        if (haze > level) { level = haze; block = 0 }
      }
      // Expanding rings while listening.
      if (orb.listening) {
        for (var k = 0; k < 2; k++) {
          var p = (orb.ripple + k * 0.5) % 1
          var wave = (1 - Math.abs(d - (outer - (outer - core) * p)) / RING) * 6.75 * p * p * (1 - p) * (0.25 + 0.55 * orb.loud)
          if (wave > level) { level = wave; block = -1 }
        }
      }
      // Speaking beat pulses.
      for (var i = 0; i < orb.pulses.length; i++) {
        var q = orb.pulses[i]
        var pulse = (1 - Math.abs(d - (core + (outer - core) * q)) / RING) * 0.8 * (1 - q) * (1 - q)
        if (pulse > level) { level = pulse; block = -1 }
      }
      // Working: a bright arc segment travelling around the housing ring.
      if (orb.working) {
        var near = 1 - Math.abs(d - core) / 0.7
        var behind = ((spin - angle) % TAU + TAU) % TAU
        if (near > 0 && behind < TAIL && near * (1 - behind / TAIL) > level) {
          level = near * (1 - behind / TAIL)
          block = 3
        }
      }
      if (level <= 0.02) continue
      cell(x, y, block >= 0 ? block : Math.min(3, Math.floor(level * 4)), level)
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
