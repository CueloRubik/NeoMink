import mink
import mink_ui

var field: TextField

proc load*() =
  field = initTextField((x: 160, y: 177, w: 480, h: 52), "Write here")
  mink.setTextInput(true)
  field.syncInputArea()

proc keyPressed*(key: string) =
  discard field.editKey(key, mink.modifierDown("shift"), mink.modifierDown("ctrl"))
  field.syncInputArea()

proc textEntered*(value: string) =
  # Commit composed text only when SDL sends an input event.
  discard field.insert(value)
  field.syncInputArea()

proc textEditing*(value: string) =
  field.preview(value)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Project title", 160, 143, 1, 225, 229, 233, 255)
  field.drawField(true)
