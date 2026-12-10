import mink

var x = 400.0
var y = 225.0

proc update*(dt: float) =
  # Each update closes part of the distance to the target.
  if mink.mouseInside():
    let blend = min(1.0, 5 * dt)
    x += (mink.mouseX() - x) * blend
    y += (mink.mouseY() - y) * blend

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(x - 16, y - 16, 32, 32, 128, 182, 160, 255)
