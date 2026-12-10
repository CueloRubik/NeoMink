import mink

var current = ""
var operation = ' '
var notice = "Press O to open a text file"

proc keyPressed*(key: string) =
  if key == "o" or key == "s": operation = key[0]

proc update*(dt: float) =
  case operation
  of 'o':
    let opened = mink.openTextDialog()
    if opened.status == textOpened:
      current = opened.text
      notice = "Loaded " & $mink.len(current) & " bytes"
  of 's':
    if mink.saveTextDialog(current) == textSaved: notice = "Saved"
  else: discard
  operation = ' '

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText(notice, 65, 110, 2, 225, 229, 233, 255)
