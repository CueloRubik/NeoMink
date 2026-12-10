import mink
import mink_ui

var input: TextField
var record = ""
var pending = false

proc configure*() =
  mink.setApplicationId("neomink-note-register")
  mink.setPersistentState(true)

proc load*() =
  record = mink.loadState()
  input = initTextField((x: 80, y: 100, w: 640, h: 40), limit = 44)
  mink.setTextInput(true)
  input.syncInputArea()

proc textEntered*(value: string) =
  discard input.insert(value)
  input.syncInputArea()

proc keyPressed*(key: string) =
  if key == "enter": pending = true
  else: discard input.editKey(key, mink.modifierDown("shift"), mink.modifierDown("ctrl"))

proc update*(dt: float) =
  if pending:
    pending = false
    let note = input.text()
    if mink.len(note) > 0:
      if mink.len(record) + mink.len(note) + 1 > 3000: record = ""
      record.add(note & "\n")
      mink.saveState(record)
      input = initTextField((x: 80, y: 100, w: 640, h: 40), limit = 44)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Note register", 80, 60, 2, 225, 229, 233, 255)
  input.drawField(true)
  let lines = splitTextLines(record, 129)
  let first = max(0, lines.len - 8)
  for index in first..<lines.len:
    mink.drawText(lines[index], 80, float(172 + (index - first) * 25), 1, 128, 182, 160, 255)
