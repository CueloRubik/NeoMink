import mink
import mink_ui

var fields: array[2, TextField]
var focused = 0
var feedback = "Complete both fields"

proc load*() =
  fields[0] = initTextField((x: 180, y: 130, w: 440, h: 40))
  fields[1] = initTextField((x: 180, y: 225, w: 440, h: 40))
  mink.setTextInput(true)
  fields[focused].syncInputArea()

proc keyPressed*(key: string) =
  case key
  of "tab": focused = nextFocus(focused, fields.len, mink.modifierDown("shift"))
  of "enter":
    # Report a validation result without discarding the typed values.
    feedback = if mink.len(fields[0].text()) > 0 and mink.len(fields[1].text()) > 0: "Saved" else: "Both fields are required"
  else: discard fields[focused].editKey(key, mink.modifierDown("shift"), mink.modifierDown("ctrl"))
  fields[focused].syncInputArea()

proc textEntered*(value: string) =
  discard fields[focused].insert(value)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("Name", 180, 100, 1, 225, 229, 233, 255)
  mink.drawText("Category", 180, 195, 1, 225, 229, 233, 255)
  for index, field in fields:
    field.drawField(index == focused)
  mink.drawText(feedback, 180, 294, 1, 128, 182, 160, 255)
