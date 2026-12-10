import mink

const labels = ["Cable", "Adapter", "Stand", "Case"]
var amount = [5, 9, 3, 8]
var active = 0

proc keyPressed*(key: string) =
  case key
  of "up": active = max(0, active - 1)
  of "down": active = min(labels.high, active + 1)
  of "left": amount[active] = max(0, amount[active] - 1)
  of "right": amount[active] = min(99, amount[active] + 1)
  else: discard

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Inventory", 90, 55, 2, 225, 229, 233, 255)
  for index, label in labels:
    let y = float(112 + 51 * index)
    if index == active: mink.fillRect(84, y - 5, 620, 36, 53, 74, 71, 255)
    mink.drawText(label, 94, y, 2, 225, 229, 233, 255)
    mink.fillRect(310, y + 1, float(amount[index] * 3), 18, 128, 182, 160, 255)
    mink.drawText($amount[index], 650, y, 2, 225, 229, 233, 255)
