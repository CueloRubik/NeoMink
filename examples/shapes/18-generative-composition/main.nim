import mink
import std/math

proc sine(angle: float): float =
  # Fold onto the central half-wave before applying the sine polynomial.
  let period = 2 * PI
  var x = angle - period * float(int(angle / period))
  if x > PI: x -= period
  elif x < -PI: x += period
  if x > PI / 2: x = PI - x
  elif x < -PI / 2: x = -PI - x
  let square = x * x
  x * (1 - square / 6 + square * square / 120 - square * square * square / 5040)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  for point in 0..<420:
    # A square-root radius distributes marks more evenly across the disk.
    let radius = sqrt(float(point)) * 9
    let angle = float(point) * PI * (3 - sqrt(5.0))
    let x = 400 + sine(angle + PI / 2) * radius
    let y = 225 + sine(angle) * radius
    let size = 4.0 + float(point mod 4)
    mink.fillRect(x, y, size, size, 100 + point mod 70, 145 + point mod 55, 170, 255)
