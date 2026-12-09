import mink

var x = 28.0

proc update*(dt: float) =
  if mink.keyDown("left"):
    x = max(0.0, x - 180.0 * dt)
  if mink.keyDown("right"):
    x = min(mink.toFloat(mink.width()) - 32.0, x + 180.0 * dt)
  if mink.keyDown("escape"):
    mink.quit()

proc draw*() =
  mink.clear(28, 25, 46, 255)
  mink.fillRect(x, 160.0, 32.0, 32.0, 178, 135, 238, 255)
