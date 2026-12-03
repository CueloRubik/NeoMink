import neomink, neomink_ui

const
  names = ["Planning", "Implementation", "Review"]
  accents: array[3, Color] = [(50, 106, 187), (97, 75, 166), (33, 120, 94)]
  target = 12
  rowTop = 164.0
  rowPitch = 92.0
  limit = 999

var totals: array[3, int]
var selection = 0
var statusTime = 0.0
var pendingDelta = 0
var minusButtons, plusButtons: array[3, Button]

proc rowButton(index, x: int): Bounds =
  (x, 179 + index * 92, 50, 44)

proc restore() =
  let data = neomink.loadState()
  var counters: array[3, int]
  var item = 0
  var digits = 0
  for ch in data:
    if ch == ',' and item < 2 and digits > 0:
      inc item
      digits = 0
    elif ch >= '0' and ch <= '9' and digits < 3:
      counters[item] = counters[item] * 10 + ord(ch) - ord('0')
      inc digits
    else:
      return
  if item == 2 and digits > 0:
    totals = counters

proc load*() =
  doAssert neomink.isApplication()
  restore()
  for index in 0..<3:
    minusButtons[index] = initButton(rowButton(index, 540), "−")
    plusButtons[index] = initButton(rowButton(index, 602), "+")
  neomink.log("Progress Log is ready. Choose a row with Up or Down. Press Space to add one.")

proc keyPressed*(key: string) =
  case key
  of "escape": neomink.quit()
  of "up": selection = (selection + 2) mod 3
  of "down": selection = (selection + 1) mod 3
  of "space", "right": inc pendingDelta
  of "left": dec pendingDelta
  else: discard

proc within(x, y, left, top, w, h: float): bool =
  return x >= left and x < left + w and y >= top and y < top + h

proc update*(dt: float) =
  statusTime = max(0.0, statusTime - dt)
  if neomink.mousePressed("left") and neomink.mouseInside():
    let x = neomink.mouseX()
    let y = neomink.mouseY()
    for index in 0..<3:
      let top = rowTop + neomink.toFloat(index) * rowPitch
      if within(x, y, 40.0, top, 640.0, 76.0):
        selection = index
        if plusButtons[index].clicked():
          inc pendingDelta
        elif minusButtons[index].clicked():
          dec pendingDelta
        break

  if pendingDelta != 0:
    let updated = min(limit, max(0, totals[selection] + pendingDelta))
    pendingDelta = 0
    if updated != totals[selection]:
      totals[selection] = updated
      neomink.saveState($totals[0] & "," & $totals[1] & "," & $totals[2])
      statusTime = 1.6

proc rect(x, y, w, h: float; c: Color) =
  neomink.fillRect(x, y, w, h, c.r, c.g, c.b, 255)

proc label(text: string; x, y: float; scale: int; c: Color) =
  neomink.drawText(text, x, y, scale, c.r, c.g, c.b, 255)

proc draw*() =
  neomink.clear(245, 247, 251, 255)
  label("Progress Log", 40.0, 26.0, 3, (31, 39, 58))
  label("Track sessions by project stage", 42.0, 79.0, 1, (82, 94, 117))
  label("STAGE", 56.0, 132.0, 1, (82, 94, 117))
  label("SESSION TARGET", 322.0, 132.0, 1, (82, 94, 117))
  label("TOTAL", 451.0, 132.0, 1, (82, 94, 117))

  for index in 0..<3:
    let y = rowTop + neomink.toFloat(index) * rowPitch
    rect(40.0, y, 640.0, 76.0, if index == selection: (235, 234, 249) else: (255, 255, 255))
    rect(40.0, y, 3.0, 76.0, accents[index])
    label(names[index], 56.0, y + 21.0, 2, (31, 39, 58))
    rect(322.0, y + 35.0, 109.0, 5.0, (199, 205, 221))
    rect(322.0, y + 35.0, 109.0 * neomink.toFloat(min(target, totals[index])) / 12.0,
         5.0, accents[index])
    label($totals[index], 458.0, y + 21.0, 2, (31, 39, 58))
    drawButton(minusButtons[index])
    drawButton(plusButtons[index], primary = true)

  label("Arrow keys to choose  |  Space to add  |  Esc to exit", 40.0, 459.0, 1, (82, 94, 117))
  if statusTime > 0.0:
    label("Saved", 612.0, 459.0, 1, (33, 120, 94))
