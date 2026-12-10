import mink

var first = 0
const visible = 8

proc keyPressed*(key: string) =
  if key == "down": inc first
  elif key == "up": dec first
  first = clamp(first, 0, 100 - visible)

proc update*(dt: float) =
  first = clamp(first - int(mink.mouseWheelY()), 0, 100 - visible)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.setDrawClip(140, 65, 520, 320)
  # Compute the row number from the scroll position instead of drawing 100 rows.
  for row in 0..<visible:
    let y = 65 + row * 40
    let shade = if row mod 2 == 0: 40 else: 34
    mink.fillRect(140, float(y), 520, 40, shade, shade + 5, shade + 12, 255)
    mink.drawText("Entry " & $(first + row + 1), 160, float(y + 12), 1, 225, 229, 233, 255)
  mink.resetDrawClip()
