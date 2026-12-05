import mink, mink_ui

const
  viewport: Bounds = (28, 94, 504, 264)
  rowHeight = 36
  paper: Color = (250, 245, 231)
  ink: Color = (43, 52, 44)
  fern: Color = (62, 94, 68)
  entries = [
    "07:15  Opened the east gate",
    "07:30  Checked the rain gauge",
    "07:45  Recorded yesterday's rainfall",
    "08:10  Cleared leaves from the footpath",
    "08:25  Marked a loose bridge plank",
    "08:40  Counted six swallows by the creek",
    "09:00  Checked the lower trail marker",
    "09:20  Refilled the water station",
    "09:45  Measured water at the ford",
    "10:05  Replaced the trail map",
    "10:25  Checked the north fence",
    "10:50  Moved branches off the trail",
    "11:10  Found fresh deer tracks",
    "11:30  Checked the west gate",
    "11:50  Returned the spare tools",
    "12:00  Closed the morning log"
  ]
  maxOffset = float(entries.len * rowHeight - viewport.h)

var offset: float

proc scroll(distance: float) =
  offset = clamp(offset + distance, 0.0, maxOffset)

proc keyPressed*(key: string) =
  case key
  of "up": scroll(-36.0)
  of "down": scroll(36.0)
  of "home": offset = 0.0
  of "end": offset = maxOffset
  of "escape": mink.quit()
  else: discard

proc keyRepeated*(key: string) =
  if key in ["up", "down"]: keyPressed(key)

proc update*(dt: float) =
  if viewport.contains(mink.mouseX(), mink.mouseY()):
    scroll(-mink.mouseWheelY() * 36.0)

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label("Field Log", 28, 26, 3, ink)
  area(viewport, (235, 231, 213))
  mink.setDrawClip(viewport.x, viewport.y, viewport.w, viewport.h)
  let top = mink.toInt(offset)
  for index in top div rowHeight ..< entries.len:
    let y = viewport.y + index * rowHeight - top
    if y >= viewport.y + viewport.h: break
    if index mod 2 == 0:
      area((viewport.x, y, viewport.w - 12, rowHeight), (241, 237, 220))
    label(entries[index], viewport.x + 14, y + 9, 1, ink)
  mink.resetDrawClip()
  let thumb = viewport.h * viewport.h div (entries.len * rowHeight)
  let travel = mink.toFloat(viewport.h - thumb)
  let y = viewport.y + mink.toInt(offset / maxOffset * travel)
  area((viewport.x + viewport.w - 7, y, 5, thumb), fern)
  label("Wheel or arrow keys  /  Home and End", 28, 380, 1, fern)
