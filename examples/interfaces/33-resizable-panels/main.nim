import mink

var divider = 290.0
var resizing = false

proc configure*() =
  mink.setResizable(true)

proc keyPressed*(key: string) =
  if key == "left": divider = max(130, divider - 20)
  elif key == "right": divider = min(670, divider + 20)

proc update*(dt: float) =
  if mink.mousePressed("left") and abs(mink.mouseX() - divider) < 10: resizing = true
  if not mink.mouseDown("left"): resizing = false
  if resizing and mink.mouseInside(): divider = clamp(mink.mouseX(), 130.0, 670.0)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(0, 0, divider, 450, 40, 45, 52, 255)
  mink.fillRect(divider - 3, 0, 6, 450, 128, 182, 160, 255)
  mink.drawText("Files", 25, 24, 1, 225, 229, 233, 255)
  mink.drawText("Preview", divider + 24, 24, 1, 225, 229, 233, 255)
