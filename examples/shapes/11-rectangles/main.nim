import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Opposite edges share dimensions so the border stays uniform.
  for y in [110.0, 330.0]:
    mink.fillRect(140, y, 520, 6, 128, 182, 160, 255)
  for x in [140.0, 654.0]:
    mink.fillRect(x, 110, 6, 220, 128, 182, 160, 255)
  # Derive the gap from a repeated stride.
  for index in 0..3:
    mink.fillRect(170 + float(index * 120), 150, 100, 140, 76, 109, 132, 255)
