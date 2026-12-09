import mink

var enabled = false

# React to press transitions so holding a control toggles only once.
proc keyPressed*(key: string) =
  if key == "space":
    enabled = not enabled

proc update*(dt: float) =
  if mink.mousePressed("left"):
    enabled = not enabled

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Draw the current state separately from the input that changes it.
  let brightness = if enabled: 182 else: 71
  mink.fillRect(300, 125, 200, 200, 95, brightness, 140, 255)
