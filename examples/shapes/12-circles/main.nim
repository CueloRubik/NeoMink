import mink
import std/math

proc disc(cx, cy: float; radius, red, green, blue, alpha: int) =
  # Each scanline is as wide as the circle at that distance from its center.
  for row in -radius..radius:
    let half = sqrt(float(radius * radius - row * row))
    mink.fillRect(cx - half, cy + float(row), half * 2 + 1, 1, red, green, blue, alpha)


proc draw*() =
  mink.clear(27, 31, 36, 255)
  # A common center makes the radius changes visible as rings.
  disc(400, 225, 150, 76, 109, 132, 255)
  disc(400, 225, 108, 128, 182, 160, 255)
  disc(400, 225, 67, 228, 189, 121, 255)
  disc(400, 225, 30, 27, 31, 36, 255)
