import mink

var openRequested = false
var preview = "Press O to open a text file"

proc keyPressed*(key: string) =
  if key == "o": openRequested = true

proc update*(dt: float) =
  if not openRequested: return
  openRequested = false
  let opened = mink.openTextDialog()
  if opened.status == textOpened:
    # Display a bounded preview from the first line of the chosen document.
    preview = ""
    for character in opened.text:
      if character in {'\n', '\r'} or mink.len(preview) == 60: break
      if character in {' '..'~'}: preview.add(character)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText(preview, 60, 95, 2, 225, 229, 233, 255)
