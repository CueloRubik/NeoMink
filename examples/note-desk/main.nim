import neomink, neomink_ui

type View = enum editor, preview

const
  window: Color = (13, 27, 29)
  foreground: Color = (224, 233, 226)
  secondary: Color = (161, 182, 181)
  mint: Color = (126, 235, 187)
  titleBox: Bounds = (48, 97, 576, 34)
  noteBox: Bounds = (48, 160, 576, 180)
  previewRows = 9

var
  view: View
  selected, firstPreview: int
  wheelRemainder: float
  title: TextField
  note: TextArea
  lines: seq[string]
  openPreview, editNote: Button
  savePending, saved, openPending, exportPending: bool
  fileMessage: string

proc syncInput() =
  case selected
  of 0: title.syncInputArea()
  of 1: note.syncInputArea()
  else: discard

proc chooseControl(index: int) =
  if selected == index: return
  title.endInteraction()
  note.endInteraction()
  selected = index
  neomink.setTextInput(selected < 2)
  syncInput()

proc switchView(next: View) =
  if view == next: return
  view = next
  if view == preview:
    title.endInteraction()
    note.endInteraction()
    neomink.setTextInput(false)
    firstPreview = 0
    wheelRemainder = 0
    lines = splitTextLines(note.text())
    savePending = true
  else:
    selected = 0
    neomink.setTextInput(true)
    syncInput()

proc load*() =
  let stored = splitTextLines(neomink.loadState(), 2)
  title = initTextField(titleBox, stored[0], limit = 128)
  note = initTextArea(noteBox, if stored.len > 1: stored[1] else: "")
  openPreview = initButton((48, 385, 174, 42), "Save & preview")
  editNote = initButton((48, 385, 174, 42), "Back to edit")
  neomink.setTextInput(true)
  syncInput()

proc textEntered*(text: string) =
  if view != editor: return
  case selected
  of 0: discard title.insert(text)
  of 1: discard note.insert(text)
  else: return
  syncInput()

proc textEditing*(text: string) =
  if view != editor: return
  case selected
  of 0: title.preview(text)
  of 1: note.preview(text)
  else: discard

proc scrollPreview(amount: int) =
  firstPreview = clamp(firstPreview + amount, 0, max(0, lines.len - previewRows))

proc keyPressed*(key: string) =
  if view == preview:
    case key
    of "enter", "escape", "space": switchView(editor)
    of "up": scrollPreview(-1)
    of "down": scrollPreview(1)
    of "home": firstPreview = 0
    of "end": firstPreview = max(0, lines.len - previewRows)
    else: discard
    return

  let composing = (selected == 0 and title.composing()) or (selected == 1 and note.composing())
  if composing: return
  let shift = neomink.modifierDown("shift")
  let ctrl = neomink.modifierDown("ctrl")
  case key
  of "escape": neomink.quit()
  of "o":
    if ctrl: openPending = true
  of "s":
    if ctrl: exportPending = true
  of "tab": chooseControl(nextFocus(selected, 3, shift))
  of "enter":
    if selected == 1 and not ctrl:
      discard note.editKey(key)
    else:
      switchView(preview)
  of "space":
    if selected == 2: switchView(preview)
  else:
    case selected
    of 0:
      if ctrl and key in ["c", "x", "v"]: discard title.clipboardKey(key)
      else: discard title.editKey(key, shift, ctrl)
    of 1: discard note.editKey(key, shift, ctrl)
    else: discard
  if view == editor: syncInput()

proc keyRepeated*(key: string) =
  if key in ["up", "down", "left", "right", "delete", "backspace"]: keyPressed(key)

proc update*(dt: float) =
  if exportPending:
    exportPending = false
    case neomink.saveTextDialog(note.text())
    of textSaved: fileMessage = "Exported the note body"
    of textSaveCancelled: fileMessage = ""
    of textSaveUnavailable: fileMessage = "Could not export the note"
    of textDestinationExists: fileMessage = "Choose a new filename to export"
  if openPending:
    openPending = false
    let picked = neomink.openTextDialog()
    case picked.status
    of textOpened:
      let imported = splitTextLines(picked.text)
      var valid = imported.len <= 128
      for line in imported:
        if system.len(line) > 128: valid = false
        for ch in line:
          if ch < ' ' or ch == '\x7f': valid = false
      if valid:
        note = initTextArea(noteBox, picked.text)
        chooseControl(1)
        syncInput()
        fileMessage = "Imported into the note"
      else:
        fileMessage = "Text exceeds the editor limits or contains tabs"
    of textCancelled: fileMessage = ""
    of textUnavailable: fileMessage = "Could not open the text file"
  if view == editor:
    let x = neomink.mouseX()
    if titleBox.clicked():
      chooseControl(0)
      title.startPointer(x)
      syncInput()
    elif noteBox.clicked():
      chooseControl(1)
      note.startPointer(x, neomink.mouseY())
      syncInput()
    if neomink.mouseDown("left"):
      if selected == 0 and title.movePointer(x): syncInput()
      if selected == 1 and note.movePointer(x): syncInput()
    else:
      title.stopPointer()
      note.stopPointer()
    if openPreview.clicked(): switchView(preview)
  elif editNote.clicked():
    switchView(editor)
  else:
    wheelRemainder -= neomink.mouseWheelY()
    let wholeRows = neomink.toInt(wheelRemainder)
    wheelRemainder -= neomink.toFloat(wholeRows)
    scrollPreview(wholeRows)

  if savePending:
    neomink.saveState(title.text() & "\n" & note.text())
    savePending = false
    saved = true

proc draw*() =
  neomink.clear(window.r, window.g, window.b, 255)
  if view == editor:
    label("Note Desk", 48, 26, 3, foreground)
    label("Title", 48, 76, 1, secondary)
    title.drawField(selected == 0)
    label("Note", 48, 139, 1, secondary)
    note.drawArea(selected == 1)
    if selected == 0 and title.composing():
      title.drawComposition(48, 350)
    elif selected == 1 and note.composing():
      note.drawComposition(48, 350)
    elif system.len(fileMessage) > 0:
      label(fileMessage, 48, 350, 1, secondary)
    else:
      label("Ctrl+O imports  /  Ctrl+S exports  /  Ctrl+Enter previews", 48, 350, 1, secondary)
    drawButton(openPreview, focused = selected == 2, primary = true)
  else:
    label("Preview", 48, 26, 3, foreground)
    neomink.setDrawClip(48, 96, 576, 246)
    label(title.text(), 48, 96, 2, foreground)
    for index in firstPreview..<min(lines.len, firstPreview + previewRows):
      label(lines[index], 48, 137 + (index - firstPreview) * 22, 1, foreground)
    neomink.resetDrawClip()
    if saved: label("Saved on this device", 48, 350, 1, mint)
    drawButton(editNote, focused = true)
