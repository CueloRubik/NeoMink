import mink

var x = 380.0
var y = 200.0

proc update*(dt: float) =
  # Sum opposing inputs so holding both directions leaves the axis unchanged.
  let horizontal = int(mink.keyDown("right")) - int(mink.keyDown("left"))
  let vertical = int(mink.keyDown("down")) - int(mink.keyDown("up"))
  x = clamp(x + float(horizontal) * 200 * dt, 0.0, float(mink.width()) - 30)
  y = clamp(y + float(vertical) * 200 * dt, 0.0, float(mink.height()) - 30)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(x, y, 30, 30, 228, 189, 121, 255)
