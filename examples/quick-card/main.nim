import neomink, neomink_ui

const
  fieldNames = ["Title", "Short note"]
  boxes: array[2, Bounds] = [(52, 138, 576, 48), (52, 229, 576, 48)]
  saveBounds: Bounds = (52, 341, 140, 46)
  paper: Color = (247, 241, 235)
  white: Color = (255, 252, 248)
  ink: Color = (48, 34, 46)
  muted: Color = (101, 79, 90)

var fields: array[2, TextField]
var saveButton: Button
var selected: int
var saveRequested, saved: bool

proc chooseControl(index: int) =
  if selected == index: return
  if selected < fields.len:
    fields[selected].endInteraction()
    neomink.setTextInput(false)
  selected = index
  if selected < fields.len:
    neomink.setTextInput(true)
    fields[selected].syncInputArea()

proc load*() =
  var previous: array[2, string]
  var index = 0
  for ch in neomink.loadState():
    if ch == '\n':
      if index == 1: break
      index = 1
    else:
      previous[index].add(ch)
  for item in 0..1:
    fields[item] = initTextField(boxes[item], previous[item])
  saveButton = initButton(saveBounds, "Save")
  neomink.setTextInput(true)
  fields[0].syncInputArea()

proc textEntered*(text: string) =
  if selected < fields.len:
    if fields[selected].insert(text): saved = false
    fields[selected].syncInputArea()

proc textEditing*(text: string) =
  if selected < fields.len: fields[selected].preview(text)

proc editSelection(key: string) =
  if selected < fields.len:
    let shift = neomink.modifierDown("shift")
    let control = neomink.modifierDown("ctrl")
    if fields[selected].editKey(key, shift, control): saved = false
    fields[selected].syncInputArea()

proc keyPressed*(key: string) =
  case key
  of "escape":
    if selected >= fields.len or not fields[selected].composing(): neomink.quit()
  of "tab":
    chooseControl(nextFocus(selected, fields.len + 1, neomink.modifierDown("shift")))
  of "enter":
    if selected >= fields.len or not fields[selected].composing(): saveRequested = true
  of "space":
    if selected == fields.len: saveRequested = true
  else: editSelection(key)

proc keyRepeated*(key: string) =
  if key in ["left", "right", "backspace", "delete"]:
    editSelection(key)

proc update*(dt: float) =
  let x = neomink.mouseX()
  if neomink.mousePressed("left"):
    for index in 0..1:
      if boxes[index].clicked():
        chooseControl(index)
        fields[index].startPointer(x)
        fields[index].syncInputArea()
    if saveButton.clicked():
      chooseControl(fields.len)
      saveRequested = true
  if selected < fields.len:
    if neomink.mouseDown("left"):
      if fields[selected].movePointer(x): fields[selected].syncInputArea()
    else:
      fields[selected].stopPointer()
  if saveRequested:
    saveRequested = false
    neomink.saveState(fields[0].text() & "\n" & fields[1].text())
    saved = true

proc draw*() =
  neomink.clear(paper.r, paper.g, paper.b, 255)
  area((24, 23, 632, 392), white)
  label("Quick Card", 52, 40, 3, ink)
  label("Capture an idea to revisit later.", 53, 88, 1, muted)
  for index in 0..1:
    label(fieldNames[index], 53, boxes[index].y - 18, 1, muted)
    fields[index].drawField(selected == index)
  if selected < fields.len and fields[selected].composing():
    fields[selected].drawComposition(53, 298)
  else:
    label("Tab changes focus · Shift + arrow keys selects text", 53, 298, 1, muted)
  drawButton(saveButton, focused = selected == fields.len, primary = true)
  if saved:
    label("Saved on this device", 210, 356, 1, (38, 104, 82))
