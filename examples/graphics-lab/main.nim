import mink

const pi = 3.14159265359

var
  smooth = true
  frozen = false
  phase = 0.0

proc keyPressed*(key: string) =
  case key
  of "space":
    smooth = not smooth
    mink.setSmoothGraphics(smooth)
  of "p": frozen = not frozen
  of "escape": mink.quit()
  else: discard

proc update*(dt: float) =
  if not frozen:
    phase += dt * 0.65
    if phase > 2.0 * pi: phase -= 2.0 * pi

proc sine(angle: float): float =
  var x = angle
  while x > pi: x -= 2.0 * pi
  while x < -pi: x += 2.0 * pi
  let square = x * x
  x * (1.0 + square * (-0.1666666667 + square * (0.0083333333 +
    square * (-0.0001984127 + square * 0.0000027557))))

proc draw*() =
  mink.clear(12, 19, 34, 255)
  mink.fillRect(20.0, 75.0, 720.0, 335.0, 20, 32, 52, 255)
  mink.drawText("Graphics Lab", 25.0, 19.0, 2, 240, 246, 255, 255)
  if mink.smoothGraphicsActive():
    mink.drawText("Smooth rendering", 572.0, 26.0, 1, 255, 172, 125, 255)
  else:
    mink.drawText("Direct rendering", 572.0, 26.0, 1, 255, 172, 125, 255)

  for column in 1..17:
    let x = 35.0 + mink.toFloat(column) * 38.0
    mink.fillRect(x + 0.5, 86.0, 0.5, 296.0, 48, 66, 94, 255)
  for row in 1..7:
    let y = 88.0 + mink.toFloat(row) * 40.0
    mink.fillRect(38.0, y + 0.5, 684.0, 0.5, 48, 66, 94, 255)

  for i in 0..14:
    let fraction = mink.toFloat(i) / 14.0
    let y = 119.25 + fraction * 237.0
    mink.strokeLine(46.25, y, 247.5, 212.5 + fraction * 18.0, 0.6 + fraction,
                    120, 170, 249, 220)
  for layer in 0..6:
    let scale = mink.toFloat(layer)
    mink.fillCircle(428.25, 234.5, 109.0 - scale * 11.25, 101, 150, 246, 20 + layer * 11)
  mink.fillCircle(428.25, 234.5, 23.75, 255, 155, 107, 255)
  for i in 0..14:
    let angle = phase + mink.toFloat(i) * 2.0 * pi / 15.0
    let x = 449.75 + sine(angle + pi * 0.5) * 148.5
    let y = 233.25 + sine(angle) * 102.5
    let size = 3.25 + mink.toFloat(i mod 4) * 2.0
    mink.strokeLine(428.25, 234.5, x, y, 0.85, 161, 192, 255, 100)
    mink.fillCircle(x, y, size, 252, 187, 138, 225)
  mink.drawText("Space  Compare rendering     P  Pause animation     Esc  Close", 25.0, 425.0,
                1, 171, 188, 213, 255)
