import mink
import mink_ui

var minus: Button
var plus: Button
var value = 0

proc load*() =
  minus = initButton((x: 240, y: 220, w: 140, h: 50), "Decrease")
  plus = initButton((x: 420, y: 220, w: 140, h: 50), "Increase")

proc keyPressed*(key: string) =
  if key == "up": inc value
  elif key == "down": dec value

proc update*(dt: float) =
  # Each button reacts only on the click transition.
  if minus.clicked(): dec value
  if plus.clicked(): inc value

proc draw*() =
  mink.clear(27, 31, 36, 255)
  minus.drawButton()
  plus.drawButton(primary = true)
  mink.drawText($value, 384, 138, 3, 225, 229, 233, 255)
