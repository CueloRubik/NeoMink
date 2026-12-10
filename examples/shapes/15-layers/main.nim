import mink
import std/math

proc disc(cx, cy: float; radius, red, green, blue, alpha: int) =
  # Each scanline is as wide as the circle at that distance from its center.
  for row in -radius..radius:
    let half = sqrt(float(radius * radius - row * row))
    mink.fillRect(cx - half, cy + float(row), half * 2 + 1, 1, red, green, blue, alpha)


proc draw*() =
  mink.clear(27, 31, 36, 255)
  # The first cluster paints the blue circle before the warmer layers.
  disc(210, 182, 90, 80, 140, 210, 165)
  disc(165, 255, 90, 235, 110, 115, 165)
  disc(255, 255, 90, 235, 200, 100, 165)
  # Reversing the order changes only the overlap colors.
  disc(645, 255, 90, 235, 200, 100, 165)
  disc(555, 255, 90, 235, 110, 115, 165)
  disc(600, 182, 90, 80, 140, 210, 165)
