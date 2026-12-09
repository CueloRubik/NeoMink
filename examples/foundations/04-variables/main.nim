import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Derive all positions from one size to keep the spacing proportional.
  let unit = 64.0
  let left = 234.0
  mink.fillRect(left, 300 - unit, unit, unit, 128, 182, 160, 255)
  mink.fillRect(left + unit * 2, 300 - unit * 2, unit, unit * 2, 128, 182, 160, 255)
  mink.fillRect(left + unit * 4, 300 - unit * 3, unit, unit * 3, 128, 182, 160, 255)
