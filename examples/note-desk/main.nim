import mink, mink_ui

type
  View = enum editor, preview
  Control = enum titleField, noteField, previewAction, importAction, exportAction
  FileAction = enum noFileAction, importText, exportText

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
  selected: Control
  firstPreview: int
  wheelRemainder: float
  title: TextField
  note: TextArea
  lines: seq[string]
  openPreview, editNote, importButton, exportButton: Button
  fileAction: FileAction
  savePending, saved: bool
  fileMessage: string

proc syncInput() =
  case selected
  of titleField: title.syncInputArea()
  of noteField: note.syncInputArea()
  else: discard

proc chooseControl(index: Control) =
  if selected == index: return
  title.endInteraction()
  note.endInteraction()
  selected = index
  mink.setTextInput(selected in {titleField, noteField})
  syncInput()

proc switchView(next: View) =
  if view == next: return
  view = next
  if view == preview:
    title.endInteraction()
    note.endInteraction()
    mink.setTextInput(false)
    firstPreview = 0
    wheelRemainder = 0
    lines = splitTextLines(note.text())
    savePending = true
  else:
    selected = titleField
    mink.setTextInput(true)
    syncInput()

proc load*() =
  let stored = splitTextLines(mink.loadState(), 2)
  title = initTextField(titleBox, stored[0], limit = 128)
  note = initTextArea(noteBox, if stored.len > 1: stored[1] else: "")
  openPreview = initButton((48, 385, 174, 42), "Save & preview")
  importButton = initButton((234, 385, 174, 42), "Import text")
  exportButton = initButton((420, 385, 174, 42), "Export text")
  editNote = initButton((48, 385, 174, 42), "Back to edit")
  mink.setTextInput(true)
  syncInput()

proc textEntered*(text: string) =
  if view != editor: return
  case selected
  of titleField: discard title.insert(text)
  of noteField: discard note.insert(text)
  else: return
  syncInput()

proc textEditing*(text: string) =
  if view != editor: return
  case selected
  of titleField: title.preview(text)
  of noteField: note.preview(text)
  else: discard

proc scrollPreview(amount: int) =
  firstPreview = clamp(firstPreview + amount, 0, max(0, lines.len - previewRows))

proc activate(control: Control) =
  case control
  of previewAction: switchView(preview)
  of importAction: fileAction = importText
  of exportAction: fileAction = exportText
  else: discard

proc keyPressed*(key: string) =
  if view == preview:
    case key
    of "enter", "escape", "space": switchView(editor)
    of "up": scrollPreview(-1)
    of "down": scrollPreview(1)
    of "pageup": scrollPreview(-previewRows)
    of "pagedown": scrollPreview(previewRows)
    of "home": firstPreview = 0
    of "end": firstPreview = max(0, lines.len - previewRows)
    else: discard
    return

  let composing = (selected == titleField and title.composing()) or (selected == noteField and note.composing())
  if composing: return
  let shift = mink.modifierDown("shift")
  let ctrl = mink.modifierDown("ctrl")
  case key
  of "escape": mink.quit()
  of "o":
    if ctrl: activate(importAction)
  of "s":
    if ctrl: activate(exportAction)
  of "tab": chooseControl(Control(nextFocus(ord(selected), ord(high(Control)) + 1, shift)))
  of "enter":
    if ctrl or selected == titleField:
      activate(previewAction)
    elif selected == noteField:
      discard note.editKey(key)
    else:
      activate(selected)
  of "space": activate(selected)
  else:
    case selected
    of titleField:
      if ctrl and key in ["c", "x", "v"]: discard title.clipboardKey(key)
      else: discard title.editKey(key, shift, ctrl)
    of noteField: discard note.editKey(key, shift, ctrl)
    else: discard
  if view == editor: syncInput()

proc keyRepeated*(key: string) =
  if key in ["up", "down", "pageup", "pagedown", "left", "right", "delete", "backspace"]: keyPressed(key)

proc update*(dt: float) =
  let pending = fileAction
  fileAction = noFileAction
  if pending == exportText:
    case mink.saveTextDialog(note.text())
    of textSaved: fileMessage = "Exported the note body"
    of textSaveCancelled: fileMessage = ""
    of textSaveUnavailable: fileMessage = "Could not export the note"
    of textDestinationExists: fileMessage = "Choose a new filename to export"
  elif pending == importText:
    let picked = mink.openTextDialog()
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
        chooseControl(noteField)
        syncInput()
        fileMessage = "Imported into the note"
      else:
        fileMessage = "Text exceeds the editor limits or contains tabs"
    of textCancelled: fileMessage = ""
    of textUnavailable: fileMessage = "Could not open the text file"
  if view == editor and pending == noFileAction:
    let x = mink.mouseX()
    if titleBox.clicked():
      chooseControl(titleField)
      title.startPointer(x)
      syncInput()
    elif noteBox.clicked():
      chooseControl(noteField)
      note.startPointer(x, mink.mouseY())
      syncInput()
    if mink.mouseDown("left"):
      if selected == titleField and title.movePointer(x): syncInput()
      if selected == noteField and note.movePointer(x): syncInput()
    else:
      title.stopPointer()
      note.stopPointer()
    if openPreview.clicked(): activate(previewAction)
    elif importButton.clicked():
      chooseControl(importAction)
      activate(importAction)
    elif exportButton.clicked():
      chooseControl(exportAction)
      activate(exportAction)
  elif view == preview and editNote.clicked():
    switchView(editor)
  elif view == preview:
    wheelRemainder -= mink.mouseWheelY()
    let wholeRows = mink.toInt(wheelRemainder)
    wheelRemainder -= mink.toFloat(wholeRows)
    scrollPreview(wholeRows)

  if savePending:
    mink.saveState(title.text() & "\n" & note.text())
    savePending = false
    saved = true

proc draw*() =
  mink.clear(window.r, window.g, window.b, 255)
  if view == editor:
    label("Note Desk", 48, 26, 3, foreground)
    label("Title", 48, 76, 1, secondary)
    title.drawField(selected == titleField)
    label("Note", 48, 139, 1, secondary)
    note.drawArea(selected == noteField)
    if selected == titleField and title.composing():
      title.drawComposition(48, 350)
    elif selected == noteField and note.composing():
      note.drawComposition(48, 350)
    elif system.len(fileMessage) > 0:
      label(fileMessage, 48, 350, 1, secondary)
    else:
      label("Ctrl+O imports  /  Ctrl+S exports  /  Ctrl+Enter previews", 48, 350, 1, secondary)
    drawButton(openPreview, focused = selected == previewAction, primary = true)
    drawButton(importButton, focused = selected == importAction)
    drawButton(exportButton, focused = selected == exportAction)
  else:
    label("Preview", 48, 26, 3, foreground)
    mink.setDrawClip(48, 96, 576, 246)
    label(title.text(), 48, 96, 2, foreground)
    for index in firstPreview..<min(lines.len, firstPreview + previewRows):
      label(lines[index], 48, 137 + (index - firstPreview) * 22, 1, foreground)
    mink.resetDrawClip()
    if saved: label("Saved on this device", 48, 350, 1, mint)
    label("Page Up / Page Down to scroll", 240, 398, 1, secondary)
    drawButton(editNote, focused = true)
