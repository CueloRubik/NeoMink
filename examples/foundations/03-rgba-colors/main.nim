import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Draw opaque swatches first as a reference for the blended color.
  mink.fillRect(170, 100, 270, 190, 82, 138, 174, 255)
  mink.fillRect(410, 165, 230, 190, 228, 189, 121, 255)
  # Lower alpha reveals both swatches where the third rectangle overlaps.
  mink.fillRect(310, 130, 230, 190, 199, 113, 148, 155)
