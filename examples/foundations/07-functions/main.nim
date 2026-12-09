import mink

proc tower(x, base, height: float) =
  # Draw from an explicit baseline so different heights stay aligned.
  mink.fillRect(x, base - height, 90, height, 76, 109, 132, 255)
  mink.fillRect(x + 12, base - height + 12, 16, 20, 228, 189, 121, 255)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Vary position and height while retaining the same geometry for each tower.
  tower(200, 360, 136)
  tower(354, 360, 258)
  tower(508, 360, 190)
