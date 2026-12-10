import mink

const labels = ["Queued", "In progress", "Complete"]
var count = [7, 12, 16]
var active = 0

proc keyPressed*(key: string) =
  case key
  of "up": active = max(0, active - 1)
  of "down": active = min(labels.high, active + 1)
  of "left": count[active] = max(0, count[active] - 1)
  of "right": count[active] = min(60, count[active] + 1)
  else: discard

proc draw*() =
  mink.clear(27, 31, 36, 255)
  var total = 0
  for value in count: total += value
  mink.drawText("Workshop dashboard", 72, 62, 2, 225, 229, 233, 255)
  mink.drawText("Total: " & $total, 580, 68, 1, 225, 229, 233, 255)
  for row, name in labels:
    let y = float(130 + row * 71)
    let weight = if total == 0: 0.0 else: float(count[row]) / float(total)
    if row == active: mink.fillRect(66, y - 8, 668, 55, 53, 74, 71, 255)
    mink.drawText(name, 74, y, 1, 225, 229, 233, 255)
    mink.fillRect(300, y - 1, 348 * weight, 22, 128, 182, 160, 255)
    mink.drawText($count[row], 676, y, 1, 225, 229, 233, 255)
