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


proc wave(samples: int; center: float; red, green, blue: int) =
  # Connect adjacent samples of the same function across a fixed domain.
  for i in 0..<samples:
    let a = float(i) / float(samples)
    let b = float(i + 1) / float(samples)
    stroke(80 + 640 * a, center - 60 * sine(a * 4 * PI),
           80 + 640 * b, center - 60 * sine(b * 4 * PI), 3, red, green, blue)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  wave(12, 125, 228, 189, 121)
  wave(96, 320, 128, 182, 160)
