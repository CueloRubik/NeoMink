import mink

proc stroke(x1, y1, x2, y2, size: float; red, green, blue: int) =
  # Sample at most one pixel apart so diagonal segments stay connected.
  let samples = max(1, int(max(abs(x2 - x1), abs(y2 - y1))))
  for i in 0..samples:
    let t = float(i) / float(samples)
    mink.fillRect(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, size, size, red, green, blue, 255)


proc draw*() =
  mink.clear(27, 31, 36, 255)
  for row in 0..3:
    for column in 0..8:
      # Offset alternating rows so neighboring tips interleave.
      let centerX = 64.0 + float(column * 76 + (row mod 2) * 38)
      let centerY = 85.0 + float(row * 90)
      let green = if (row + column) mod 2 == 0: 182 else: 130
      for direction in [-1.0, 1.0]:
        stroke(centerX - 34, centerY, centerX, centerY + direction * 38, 2, 128, green, 160)
        stroke(centerX, centerY + direction * 38, centerX + 34, centerY, 2, 128, green, 160)
