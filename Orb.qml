import QtQuick
import qs.Commons
import qs.Commons as Commons
import "OrbArt.js" as Art

Item {
  id: root

  // idle, listening, working, speaking or asking
  property string mode: "idle"
  property real level: 0
  property color listenColor: Commons.Color.accent
  property int cols: 41
  property int dot: 3
  property real rest: 0
  property bool framed: false

  readonly property bool moves: Style.duration(1000) > 0
  readonly property bool active: mode !== "idle"
  readonly property color tint: mode === "listening" ? listenColor : active ? Commons.Color.accent : Commons.Color.muted

  implicitWidth: cols * 2 * dot
  implicitHeight: implicitWidth

  property var orb: ({ fill: 0, loud: 0, wobble: 0, swell: 0, glow: 0, drift: 0, ripple: 0, turn: 0, hollow: 0, scale: 0.7, pulses: [], listening: false, working: false })
  property var ramp: []
  property var motion: ({ clock: 0, last: 0, size: 0.7, sizeSpeed: 0, loud: 0, loudSpeed: 0, kick: 0, kickSpeed: 0, press: 0, beat: -9, red: -1, green: 0, blue: 0 })

  function beat() {
    if (!moves || motion.clock - motion.beat < 0.2) return
    motion.beat = motion.clock
    motion.kick = 1
    motion.kickSpeed = 0
    if (orb.pulses.length < 6) orb.pulses.push(0)
  }

  function spring(name, to, stiffness, damping, dt) {
    var m = motion, speed = name + "Speed"
    for (var i = 0; i < 4; i++) {
      m[speed] += (stiffness * (to - m[name]) - 2 * damping * Math.sqrt(stiffness) * m[speed]) * dt / 4
      m[name] += m[speed] * dt / 4
    }
  }

  function makeRamp(dt) {
    var m = motion, f = m.red < 0 || !moves ? 1 : 1 - Math.exp(-dt / 0.1)
    if (m.red < 0) m.red = 0
    m.red += (tint.r - m.red) * f
    m.green += (tint.g - m.green) * f
    m.blue += (tint.b - m.blue) * f
    var c = Qt.rgba(m.red, m.green, m.blue, 1), back = Commons.Color.background, front = Commons.Color.foreground
    function turned(degrees) { return Qt.hsva(((c.hsvHue < 0 ? 0 : c.hsvHue) + degrees / 360 + 1) % 1, c.hsvSaturation, c.hsvValue, 1) }
    function mix(a, b, t) { return [255 * (a.r + (b.r - a.r) * t), 255 * (a.g + (b.g - a.g) * t), 255 * (a.b + (b.b - a.b) * t)] }
    ramp = [mix(turned(-32), back, 0.3), mix(c, c, 0), mix(turned(32), front, 0.35), mix(front, front, 0)]
  }

  function tick() {
    var now = Date.now() / 1000, m = motion, o = orb
    var dt = m.last ? Math.min(0.1, now - m.last) : 0.033
    m.last = now
    m.clock += dt
    var hears = mode === "listening", asks = mode === "asking", speaks = mode === "speaking"
    var size = hears ? 0.84 + 0.16 * level : speaks ? 0.86 : asks ? 0.8 : mode === "working" ? 0.74 : 0.7
    function ease(from, to, seconds) { return moves ? from + (to - from) * (1 - Math.exp(-dt / seconds)) : to }
    if (moves) {
      spring("size", size, 400, 0.6, dt)
      spring("loud", hears ? level : 0, 400, 1, dt)
      spring("kick", 0, 200, 0.45, dt)
    } else {
      m.size = size
      m.loud = hears ? level : 0
    }
    if (speaks && m.clock - m.beat > 0.65) beat()
    o.pulses = o.pulses.map(function(p) { return p + dt * 1.6 * (1.15 - p) }).filter(function(p) { return p < 1 })
    o.fill = ease(o.fill, active ? 1 : rest, 0.15)
    o.hollow = ease(o.hollow, hears ? 1 : 0, 0.13)
    o.wobble = ease(o.wobble, hears ? 0.03 : speaks ? 0.035 : active ? 0.02 : 0, 0.2)
    o.loud = clamp01(m.loud)
    o.listening = hears
    o.working = mode === "working"
    if (moves) {
      o.drift = m.clock / 7 * Math.PI * 2 % (Math.PI * 2)
      o.ripple = m.clock / 2.4 % 1
      o.turn = m.clock / 1.4 % 1
    }
    o.swell = asks && moves ? 0.5 - 0.5 * Math.cos(m.clock / 1.6 * Math.PI) : 0
    o.glow = 0.06 + o.fill * (0.14 + 0.10 * o.swell + 0.16 * o.loud + 0.14 * m.kick)
    o.scale = Math.min(1, m.size * (1 + 0.045 * m.kick))
    makeRamp(dt)
    canvas.requestPaint()
    if (!active && Math.abs(o.fill - rest) < 0.01 && Math.abs(m.size - size) < 0.002 && Math.abs(m.kick) < 0.01 && Math.abs(tint.r - m.red) < 0.01) timer.settled = true
  }

  function clamp01(v) { return v < 0 ? 0 : v > 1 ? 1 : v }
  function wake() { timer.settled = false }

  onModeChanged: wake()
  onLevelChanged: if (mode === "listening") wake()
  onTintChanged: wake()
  onColsChanged: wake()
  onVisibleChanged: { motion.last = 0; wake() }

  Timer {
    id: timer
    property bool settled: false
    interval: 33
    repeat: true
    triggeredOnStart: true
    running: root.visible && !settled
    onTriggered: root.tick()
  }

  // High-resolution camera-lens eye (reference: a glossy lens in a silver rim
  // on a brushed black plate), drawn with smooth gradients and arcs at 4x
  // backing resolution, scaled down with smoothing. The tick() animation
  // state in `orb` (scale, loud, swell, drift, ripple, turn, pulses, glow,
  // listening, working) drives brightness, pupil size and the travelling
  // rim arc exactly as the old pixel version did. Revert: restore
  // Orb.qml.bak-20261222-pre-hires (pixel Art.draw/Art.ring rendering).
  Canvas {
    id: canvas
    width: root.cols * 8
    height: root.cols * 8
    transformOrigin: Item.TopLeft
    scale: root.dot / 4
    smooth: true
    antialiasing: true
    onPaint: {
      var c = getContext("2d")
      var orb = root.orb
      var SS = 4
      var W = width, C = W / 2
      var TAU = Math.PI * 2
      function rgba(r, g, b, a) { return "rgba(" + Math.round(r) + "," + Math.round(g) + "," + Math.round(b) + "," + a + ")" }
      function circle(r) { c.beginPath(); c.arc(C, C, r, 0, TAU); }
      function fillCircle(r, style) { circle(r); c.fillStyle = style; c.fill(); }
      function strokeCircle(r, style, w) { circle(r); c.strokeStyle = style; c.lineWidth = w; c.stroke(); }
      function arcStroke(r, a0, a1, style, w) {
        c.beginPath(); c.arc(C, C, r, a0, a1); c.strokeStyle = style; c.lineWidth = w; c.lineCap = "round"; c.stroke()
      }
      c.clearRect(0, 0, W, W)
      c.lineCap = "butt"

      var outerCells = (root.cols / 2 - 0.5) * 0.9 * orb.scale
      var coreR = outerCells * 0.8 * (1 + 0.035 * orb.swell) * 2 * SS
      var outerR = outerCells * 2 * SS
      var rimW = Math.max(2 * SS, coreR * 0.16)
      var rimOuterR = coreR + rimW / 2
      var barrelR = coreR - rimW / 2
      var lensR = barrelR * 0.84
      var pupilR = lensR * (0.30 + 0.06 * orb.loud + 0.08 * orb.swell)
      var spin = orb.turn * TAU

      // Framed backdrop: a brushed black plate with faint vertical streaks.
      if (root.framed) {
        var plateHalf = Math.min(Art.frameRadius(root.cols, orb) * 2 * SS, C - 2 * SS)
        var rad = Math.max(2 * SS, plateHalf * 0.16)
        var x0 = C - plateHalf, y0 = C - plateHalf, x1 = C + plateHalf, y1 = C + plateHalf
        c.beginPath()
        c.moveTo(x0 + rad, y0); c.lineTo(x1 - rad, y0); c.quadraticCurveTo(x1, y0, x1, y0 + rad)
        c.lineTo(x1, y1 - rad); c.quadraticCurveTo(x1, y1, x1 - rad, y1)
        c.lineTo(x0 + rad, y1); c.quadraticCurveTo(x0, y1, x0, y1 - rad)
        c.lineTo(x0, y0 + rad); c.quadraticCurveTo(x0, y0, x0 + rad, y0)
        c.closePath()
        var plateGrad = c.createLinearGradient(x0, y0, x0, y1)
        plateGrad.addColorStop(0, "#26282b"); plateGrad.addColorStop(0.5, "#0c0d0e"); plateGrad.addColorStop(1, "#141517")
        c.fillStyle = plateGrad; c.fill()
        c.save(); c.clip()
        for (var i = 0; i < 70; i++) {
          var f1 = Math.abs(Math.sin(i * 127.1) * 43758.5453) % 1
          var f2 = Math.abs(Math.sin(i * 311.7) * 12543.21) % 1
          var sx = x0 + f1 * (x1 - x0)
          c.beginPath(); c.moveTo(sx, y0); c.lineTo(sx, y1)
          c.strokeStyle = rgba(255, 255, 255, 0.015 + 0.035 * f2); c.lineWidth = Math.max(1, SS * 0.5); c.stroke()
        }
        c.restore()
        c.strokeStyle = rgba(255, 255, 255, 0.10); c.lineWidth = Math.max(1, SS * 0.5); c.stroke()
      }

      // Halo outside the rim while glowing.
      if (orb.glow > 0.10) {
        var halo = c.createRadialGradient(C, C, rimOuterR, C, C, outerR * 1.30)
        halo.addColorStop(0, rgba(230, 230, 235, Math.min(0.35, (orb.glow - 0.10) * 1.6)))
        halo.addColorStop(1, rgba(230, 230, 235, 0))
        fillCircle(outerR * 1.30, halo)
      }

      // Silver metal rim.
      var rimGrad = c.createLinearGradient(C - rimOuterR, C - rimOuterR, C + rimOuterR, C + rimOuterR)
      rimGrad.addColorStop(0, "#e9ebee"); rimGrad.addColorStop(0.35, "#9aa0a6"); rimGrad.addColorStop(0.55, "#d6dade")
      rimGrad.addColorStop(0.78, "#767c83"); rimGrad.addColorStop(1, "#ccd1d6")
      fillCircle(rimOuterR, rimGrad)
      strokeCircle(rimOuterR - rimW * 0.06, rgba(255, 255, 255, 0.20), Math.max(1, SS * 0.6))
      // Working: a bright segment travelling around the rim.
      if (orb.working) arcStroke(coreR, spin - TAU * 0.7, spin, rgba(250, 250, 252, 0.95), rimW * 0.92)

      // Black barrel inside the rim.
      var barrelGrad = c.createRadialGradient(C, C, lensR * 0.6, C, C, barrelR)
      barrelGrad.addColorStop(0, "#070808"); barrelGrad.addColorStop(0.75, "#101214"); barrelGrad.addColorStop(1, "#2c2f33")
      fillCircle(barrelR, barrelGrad)
      strokeCircle(barrelR - SS, rgba(0, 0, 0, 0.6), Math.max(1, SS * 0.8))

      // Glass dome: dark convex lens, brightest toward the upper left.
      var glassGrad = c.createRadialGradient(C - lensR * 0.32, C - lensR * 0.32, lensR * 0.08, C, C, lensR * 1.02)
      glassGrad.addColorStop(0, "#565e66"); glassGrad.addColorStop(0.32, "#1a1d20")
      glassGrad.addColorStop(0.72, "#060708"); glassGrad.addColorStop(1, "#020304")
      fillCircle(lensR, glassGrad)

      // State glow over the glass: breathing while working, hot while listening.
      var glowA = orb.listening ? 0.16 + 0.34 * orb.loud
        : orb.working ? 0.10 + 0.10 * (0.5 + 0.5 * Math.sin(orb.drift * 2))
        : 0.04 + 0.10 * orb.fill + 0.14 * orb.swell
      if (glowA > 0.01) {
        var glowGrad = c.createRadialGradient(C, C, lensR * 0.1, C, C, lensR)
        glowGrad.addColorStop(0, rgba(240, 244, 248, Math.min(0.55, glowA)))
        glowGrad.addColorStop(1, rgba(240, 244, 248, 0))
        fillCircle(lensR, glowGrad)
      }

      // Dome reflections, clipped to the glass.
      c.save()
      circle(lensR); c.clip()
      arcStroke(lensR * 0.86, Math.PI * 1.10, Math.PI * 1.84, rgba(238, 242, 246, 0.42), lensR * 0.20)
      arcStroke(lensR * 0.80, Math.PI * 1.16, Math.PI * 1.78, rgba(255, 255, 255, 0.72), lensR * 0.085)
      arcStroke(lensR * 0.95, Math.PI * 1.22, Math.PI * 1.70, rgba(255, 255, 255, 0.16), lensR * 0.10)
      arcStroke(lensR * 0.66, Math.PI * 0.94, Math.PI * 1.16, rgba(230, 235, 240, 0.20), lensR * 0.10)
      arcStroke(lensR * 0.68, Math.PI * 1.84, Math.PI * 2.06, rgba(230, 235, 240, 0.14), lensR * 0.10)
      arcStroke(lensR * 0.92, Math.PI * 0.28, Math.PI * 0.72, rgba(230, 235, 240, 0.10), lensR * 0.07)
      c.restore()
      strokeCircle(lensR * 0.62, rgba(235, 240, 245, 0.10), Math.max(1, SS * 0.7))
      strokeCircle(lensR * 0.42, rgba(235, 240, 245, 0.07), Math.max(1, SS * 0.6))
      // Bright bezel where glass meets barrel.
      strokeCircle(lensR, rgba(225, 230, 235, 0.55 + 0.3 * Math.min(1, glowA)), Math.max(1.5, rimW * 0.18))

      // Pupil disc with a tiny bright specular dot at its centre.
      var pupilGrad = c.createRadialGradient(C, C, 0, C, C, pupilR)
      pupilGrad.addColorStop(0, "#23272c"); pupilGrad.addColorStop(0.55, "#0a0c0e"); pupilGrad.addColorStop(1, "#020304")
      fillCircle(pupilR, pupilGrad)
      var dotGrad = c.createRadialGradient(C, C, 0, C, C, pupilR * 0.42)
      dotGrad.addColorStop(0, "rgba(255,255,255,0.98)"); dotGrad.addColorStop(0.35, "rgba(240,244,248,0.85)")
      dotGrad.addColorStop(1, "rgba(240,244,248,0)")
      fillCircle(pupilR * 0.42, dotGrad)

      // Listening ripples and speaking pulses, expanding outside the rim.
      if (orb.listening) {
        for (var k = 0; k < 2; k++) {
          var p = (orb.ripple + k * 0.5) % 1
          var rr = rimOuterR + (outerR - rimOuterR) * p + SS
          strokeCircle(rr, rgba(235, 235, 240, 0.55 * p * p * (1 - p) * 4 * (0.25 + 0.55 * orb.loud)), Math.max(1.2, SS * 0.7))
        }
      }
      for (var j = 0; j < orb.pulses.length; j++) {
        var q = orb.pulses[j]
        var pr = rimOuterR + (outerR - rimOuterR) * q
        strokeCircle(pr, rgba(240, 240, 245, 0.65 * (1 - q) * (1 - q)), Math.max(1.2, SS * 0.7))
      }
    }
  }
}
