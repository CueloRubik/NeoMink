import mink

const tasks = ["Gather requirements", "Prepare prototype", "Review changes", "Deliver package"]
var done: array[tasks.len, bool]
var active = 0

proc keyPressed*(key: string) =
  if key == "up": active = max(0, active - 1)
  elif key == "down": active = min(tasks.high, active + 1)
  elif key == "space": done[active] = not done[active]

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Tasks", 110, 55, 2, 225, 229, 233, 255)
  for index, task in tasks:
    let y = float(106 + 52 * index)
    if index == active: mink.fillRect(100, y - 7, 600, 40, 53, 74, 71, 255)
    let mark = if done[index]: "[x] " else: "[ ] "
    mink.drawText(mark & task, 115, y, 2, 225, 229, 233, 255)
