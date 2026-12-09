import mink

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Draw both choices in a neutral state before evaluating the condition.
  mink.fillRect(154, 125, 216, 200, 65, 71, 80, 255)
  mink.fillRect(430, 125, 216, 200, 65, 71, 80, 255)
  # Ignore positions outside the active area so neither choice is highlighted.
  if mink.mouseInside():
    let x = if mink.mouseX() < 400: 154.0 else: 430.0
    mink.fillRect(x, 125, 216, 200, 128, 182, 160, 255)
