import QtQuick

// Sang's mark, as in its app icon (public/icons/icon.svg in Sang): two
// rounded play triangles, the front one amber, a second behind it at 45%.
// Off, both take one plain color (the bar's dimmed text).
Canvas {
  id: mark
  property real size: 14
  property bool brand: true
  property color color: "white"                 // used when brand is false
  readonly property color front: brand ? "#ffb938" : color
  readonly property color back: brand ? "#f5a524" : color
  width: size
  height: size
  onFrontChanged: requestPaint()
  onBackChanged: requestPaint()
  onSizeChanged: requestPaint()
  onPaint: {
    var c = getContext("2d")
    // Drawn on the icon's 512 grid; the pair spans x 150-404, y 116-396.
    var s = size / 288
    c.reset()
    c.scale(s, s)
    c.translate(-133, -112)
    function tri(dx, dy, fill, alpha) {
      c.globalAlpha = alpha
      c.fillStyle = fill
      c.beginPath()
      c.moveTo(150 + dx, 140 + dy)
      c.quadraticCurveTo(150 + dx, 116 + dy, 171 + dx, 128 + dy)
      c.lineTo(328 + dx, 220 + dy)
      c.quadraticCurveTo(348 + dx, 232 + dy, 328 + dx, 244 + dy)
      c.lineTo(171 + dx, 336 + dy)
      c.quadraticCurveTo(150 + dx, 348 + dy, 150 + dx, 324 + dy)
      c.closePath()
      c.fill()
    }
    tri(0, 0, mark.back, 0.45)
    tri(56, 48, mark.front, 1)
  }
}
