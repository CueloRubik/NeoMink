import mink

var paddle = 350.0
var x = 390.0
var y = 200.0
var vx = 185.0
var vy = 180.0

proc update*(dt: float) =
  let direction = int(mink.keyDown("right")) - int(mink.keyDown("left"))
  paddle = clamp(paddle + float(direction) * 300 * dt, 0.0, 700.0)
  if mink.keyDown("space") or y > 450:
    x = 390
    y = 200
    vy = 180
  # Check the paddle surface only when the ball crosses it on the way down.
  let previousY = y
  x = clamp(x + vx * dt, 0.0, 784.0)
  y = max(0.0, y + vy * dt)
  if x == 0 or x == 784: vx = -vx
  if y == 0: vy = abs(vy)
  if vy > 0 and previousY + 16 <= 420 and y + 16 >= 420 and x + 16 > paddle and x < paddle + 100:
    y = 404
    vy = -abs(vy)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(paddle, 420, 100, 12, 128, 182, 160, 255)
  mink.fillRect(x, y, 16, 16, 228, 189, 121, 255)
