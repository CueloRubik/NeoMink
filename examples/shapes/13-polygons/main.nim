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

proc stroke(x1, y1, x2, y2, size: float; red, green, blue: int) =
  # Sample at most one pixel apart so diagonal segments stay connected.
  let samples = max(1, int(max(abs(x2 - x1), abs(y2 - y1))))
  for i in 0..samples:
    let t = float(i) / float(samples)
    mink.fillRect(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, size, size, red, green, blue, 255)


proc polygon(cx, cy, radius: float; sides, red, green, blue: int) =
  # Include the last-to-first edge by wrapping the next vertex.
  for point in 0..<sides:
    let current = 2 * PI * float(point) / float(sides) - PI / 2
    let next = 2 * PI * float((point + 1) mod sides) / float(sides) - PI / 2
    stroke(cx + radius * sine(current + PI / 2), cy + radius * sine(current),
           cx + radius * sine(next + PI / 2), cy + radius * sine(next), 3, red, green, blue)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Preserve the radius so the edge count is the variable being compared.
  polygon(150, 220, 90, 3, 228, 189, 121)
  polygon(400, 220, 90, 5, 128, 182, 160)
  polygon(650, 220, 90, 8, 125, 165, 199)
