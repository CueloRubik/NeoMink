import neomink, neomink_ui

type View = enum editor, preview

const
  window: Color = (13, 27, 29)
  foreground: Color = (224, 233, 226)
  secondary: Color = (161, 182, 181)
  mint: Color = (126, 235, 187)
  captions = ["Title", "Note"]

var
  view: View
  selected: int
  fields: array[2, TextField]
  boxes: array[2, Bounds]
  openPreview, editNote: Button
  savePending, saved: bool

proc switchView(next: View) =
  if view == next: return
  if selected < fields.len: fields[selected].endInteraction()
  view = next
  if view == preview:
    neomink.setTextInput(false)
    savePending = true
  else:
    selected = 0
    neomink.setTextInput(true)
    fields[0].syncInputArea()

proc chooseControl(index: int) =
  if selected == index: return
  if selected < fields.len: fields[selected].endInteraction()
  neomink.setTextInput(false)
  selected = index
  if selected < fields.len:
    neomink.setTextInput(true)
    fields[selected].syncInputArea()

proc load*() =
  var stored: array[2, string]
  var index = 0
  for ch in neomink.loadState():
    if ch == '\n':
      if index == 1: break
      inc index
    else:
      stored[index].add(ch)

  var layout = verticalStack((48, 115, 576, 160), 34)
  for slot in 0..1:
    boxes[slot] = layout.takeRow(44)
    fields[slot] = initTextField(boxes[slot], stored[slot], limit = 128)

  openPreview = initButton((48, 316, 150, 42), "Save & preview")
  editNote = initButton((48, 316, 150, 42), "Back to edit")
  neomink.setTextInput(true)
  fields[0].syncInputArea()

proc textEntered*(text: string) =
  if view == editor and selected < fields.len:
    if fields[selected].insert(text): saved = false
    fields[selected].syncInputArea()

proc textEditing*(text: string) =
  if view == editor and selected < fields.len:
    fields[selected].preview(text)

proc forwardEdit(key: string) =
  let shift = neomink.modifierDown("shift")
  let ctrl = neomink.modifierDown("ctrl")
  let changed = if ctrl and key in ["c", "x", "v"]: fields[selected].clipboardKey(key)
                else: fields[selected].editKey(key, shift, ctrl)
  if changed: saved = false
  fields[selected].syncInputArea()

proc keyPressed*(key: string) =
  if view == preview:
    if key in ["enter", "escape", "space"]: switchView(editor)
    return
  let composing = selected < fields.len and fields[selected].composing()
  case key
  of "escape":
    if not composing: neomink.quit()
  of "tab":
    chooseControl(nextFocus(selected, fields.len + 1, neomink.modifierDown("shift")))
  of "enter":
    if not composing: switchView(preview)
  of "space":
    if selected == fields.len: switchView(preview)
  else:
    if selected < fields.len: forwardEdit(key)

proc keyRepeated*(key: string) =
  if view == editor and selected < fields.len and key in ["left", "right", "delete", "backspace"]:
    forwardEdit(key)

proc update*(dt: float) =
  if view == editor:
    let x = neomink.mouseX()
    for index in 0..1:
      if boxes[index].clicked():
        chooseControl(index)
        fields[index].startPointer(x)
        fields[index].syncInputArea()
    if selected < fields.len:
      if neomink.mouseDown("left"):
        if fields[selected].movePointer(x): fields[selected].syncInputArea()
      else:
        fields[selected].stopPointer()
    if openPreview.clicked(): switchView(preview)
  elif editNote.clicked():
    switchView(editor)
  if savePending:
    neomink.saveState(fields[0].text() & "\n" & fields[1].text())
    savePending = false
    saved = true

proc draw*() =
  neomink.clear(window.r, window.g, window.b, 255)
  if view == editor:
    label("Note Desk", 48, 26, 3, foreground)
    for index in 0..1:
      label(captions[index], 48, boxes[index].y - 22, 1, secondary)
      fields[index].drawField(selected == index)
    if selected < fields.len and fields[selected].composing():
      fields[selected].drawComposition(48, 280)
    else:
      label("Ctrl+C copy  ·  Ctrl+X cut  ·  Ctrl+V paste", 48, 280, 1, secondary)
    drawButton(openPreview, focused = selected == fields.len, primary = true)
  else:
    label("Preview", 48, 26, 3, foreground)
    neomink.setDrawClip(48, 100, 576, 160)
    label(fields[0].text(), 48, 106, 2, foreground)
    label(fields[1].text(), 48, 161, 1, secondary)
    neomink.resetDrawClip()
    if saved: label("Saved on this device", 48, 280, 1, mint)
    drawButton(editNote, focused = true)
