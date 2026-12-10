import mink

var x = 110.0
var y = 110.0

proc update*(dt: float) =
  if mink.mouseInside():
    x = mink.mouseX() - 18
    y = mink.mouseY() - 18

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # All four separating edges must overlap for a collision.
  let overlap = x < 540 and x + 36 > 260 and y < 310 and y + 36 > 140
  let red = if overlap: 237 else: 128
  mink.fillRect(260, 140, 280, 170, red, 132, 160, 255)
  mink.fillRect(x, y, 36, 36, 228, 189, 121, 255)
