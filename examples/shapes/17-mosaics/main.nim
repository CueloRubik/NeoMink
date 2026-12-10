import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  let colors = [(64, 104, 135), (128, 182, 160), (228, 189, 121), (161, 109, 143)]
  for row in 0..<8:
    for column in 0..<14:
      # Changing the formula redistributes tiles while leaving the grid intact.
      let (red, green, blue) = colors[(row * row + column * 3 + row * column) mod colors.len]
      mink.fillRect(float(52 + column * 50), float(27 + row * 50), 45, 45,
                    red, green, blue, 255)
