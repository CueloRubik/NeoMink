import mink

var x = 55.0
var y = 85.0
var vx = 230.0
var vy = 155.0

proc update*(dt: float) =
  # Move in canvas units per second, then turn at each boundary.
  let limitX = float(mink.width()) - 36
  let limitY = float(mink.height()) - 36
  x = clamp(x + vx * dt, 0.0, limitX)
  y = clamp(y + vy * dt, 0.0, limitY)
  if x == 0 or x == limitX: vx = -vx
  if y == 0 or y == limitY: vy = -vy

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(x, y, 36, 36, 128, 182, 160, 255)
