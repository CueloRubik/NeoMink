import mink

proc stroke(x1, y1, x2, y2, size: float; red, green, blue: int) =
  # Sample at most one pixel apart so diagonal segments stay connected.
  let samples = max(1, int(max(abs(x2 - x1), abs(y2 - y1))))
  for i in 0..samples:
    let t = float(i) / float(samples)
    mink.fillRect(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, size, size, red, green, blue, 255)


proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Thin guides establish a common origin and scale.
  for column in 1..15:
    mink.fillRect(float(column * 50), 30, 1, 380, 65, 71, 80, 255)
  for row in 1..8:
    mink.fillRect(30, float(row * 50), 740, 1, 65, 71, 80, 255)
  stroke(100, 350, 700, 100, 3, 128, 182, 160)
  stroke(100, 100, 700, 350, 3, 228, 189, 121)
