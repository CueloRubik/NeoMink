import mink

proc draw*() =
  # Paint the background first so it covers the entire canvas.
  mink.clear(27, 31, 36, 255)
  # A fixed rectangle makes the paint order immediately visible.
  mink.fillRect(290, 160, 220, 130, 128, 182, 160, 255)
