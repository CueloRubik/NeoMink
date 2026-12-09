import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Share one drawing rule across every cell and vary its shade by parity.
  for row in 0..<5:
    for column in 0..<8:
      let shade = if (column + row) mod 2 == 0: 182 else: 112
      mink.fillRect(172 + float(column * 58), 84 + float(row * 58),
                    50, 50, 95, shade, 140, 255)
