import mink
import mink_ui

var files: seq[string]
var index = 0
var preview = ""

proc load*() =
  files = splitTextLines(mink.readText("index.txt"))
  if files.len > 0 and mink.len(files[^1]) == 0: files.setLen(files.len - 1)
  if files.len > 0: preview = mink.readText(files[index])

proc keyPressed*(key: string) =
  if files.len == 0: return
  if key == "up": index = max(0, index - 1)
  elif key == "down": index = min(files.high, index + 1)
  else: return
  preview = mink.readText(files[index])

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Resources", 60, 52, 2, 225, 229, 233, 255)
  for row, name in files:
    let y = float(112 + row * 42)
    if row == index: mink.fillRect(53, y - 5, 280, 34, 53, 74, 71, 255)
    mink.drawText(name, 60, y, 1, 225, 229, 233, 255)
  for row, line in splitTextLines(preview):
    mink.drawText(line, 370, float(112 + row * 26), 1, 128, 182, 160, 255)
