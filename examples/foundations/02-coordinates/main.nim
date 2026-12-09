import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Measure from the top-left origin and subtract the marker size at far edges.
  let right = float(mink.width()) - 44
  let bottom = float(mink.height()) - 44
  for x in [20.0, right]:
    for y in [20.0, bottom]:
      mink.fillRect(x, y, 24, 24, 128, 182, 160, 255)
  # Subtract half the marker size to align its center with the canvas center.
  mink.fillRect(float(mink.width()) / 2 - 12, float(mink.height()) / 2 - 12,
                24, 24, 228, 189, 121, 255)
