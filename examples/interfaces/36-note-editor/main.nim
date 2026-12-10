import mink
import mink_ui

var notes: TextArea
var saveRequested = false

proc configure*() =
  mink.setApplicationId("neomink-mini-notes")
  mink.setPersistentState(true)

proc load*() =
  notes = initTextArea((x: 120, y: 100, w: 560, h: 275), mink.loadState())
  mink.setTextInput(true)
  notes.syncInputArea()

proc keyPressed*(key: string) =
  let control = mink.modifierDown("ctrl")
  if control and key == "s": saveRequested = true
  else: discard notes.editKey(key, mink.modifierDown("shift"), control)

proc textEntered*(value: string) =
  discard notes.insert(value)
  notes.syncInputArea()

proc update*(dt: float) =
  if saveRequested:
    mink.saveState(notes.text())
    saveRequested = false

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Notes", 120, 66, 2, 225, 229, 233, 255)
  notes.drawArea(true)
