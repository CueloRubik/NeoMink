import neoferret

type Color = tuple[r, g, b: int]

const
  fieldNames = ["Título", "Nota breve"]
  fieldTop = [138, 229]
  fieldLimit = 64
  paper: Color = (247, 241, 235)
  white: Color = (255, 252, 248)
  plum: Color = (91, 56, 90)
  ink: Color = (48, 34, 46)
  muted: Color = (101, 79, 90)

var fields: array[2, string]
var selected: int
var composition: string
var saveRequested, saved: bool

proc anchorInput() =
  neoferret.setTextInputArea(52, fieldTop[selected], 576, 48, 0)

proc chooseField(index: int) =
  if selected != index:
    if neoferret.len(composition) > 0:
      neoferret.setTextInput(false)
      neoferret.setTextInput(true)
      composition = ""
    selected = index
    anchorInput()

proc load*() =
  var index = 0
  for ch in neoferret.loadState():
    if ch == '\n':
      if index == 1: break
      index = 1
    else:
      fields[index].add(ch)
  neoferret.setTextInput(true)
  anchorInput()

proc textEntered*(text: string) =
  composition = ""
  for ch in text:
    if ch < ' ' or ch == '\x7f':
      return
  if neoferret.len(text) <= fieldLimit - neoferret.len(fields[selected]):
    fields[selected].add(text)
    saved = false

proc textEditing*(text: string) =
  composition = text

proc keyPressed*(key: string) =
  case key
  of "escape":
    neoferret.quit()
  of "tab":
    chooseField(1 - selected)
  of "enter":
    if neoferret.len(composition) == 0: saveRequested = true
  of "backspace":
    if neoferret.len(composition) == 0 and neoferret.len(fields[selected]) > 0:
      var start = neoferret.len(fields[selected]) - 1
      while start > 0 and (ord(fields[selected][start]) and 192) == 128:
        dec start
      fields[selected].setLen(start)
      saved = false
  else: discard

proc update*(dt: float) =
  if neoferret.mousePressed("left"):
    let x = neoferret.mouseX()
    let y = neoferret.mouseY()
    if x >= 52.0 and x < 628.0:
      for index in 0..1:
        let top = neoferret.toFloat(fieldTop[index])
        if y >= top and y < top + 48.0:
          chooseField(index)
    if x >= 52.0 and x < 192.0 and y >= 341.0 and y < 387.0 and neoferret.len(composition) == 0:
      saveRequested = true
  if saveRequested:
    saveRequested = false
    neoferret.saveState(fields[0] & "\n" & fields[1])
    saved = true

proc rect(x, y, w, h: float; c: Color) =
  neoferret.fillRect(x, y, w, h, c.r, c.g, c.b, 255)

proc label(text: string; x, y: float; scale: int; c: Color) =
  neoferret.drawText(text, x, y, scale, c.r, c.g, c.b, 255)

proc draw*() =
  neoferret.clear(paper.r, paper.g, paper.b, 255)
  rect(24, 23, 632, 392, white)
  label("Ficha rápida", 52, 40, 3, ink)
  label("Registra una idea para retomarla más tarde.", 53, 88, 1, muted)
  for index in 0..1:
    let top = neoferret.toFloat(fieldTop[index])
    label(fieldNames[index], 53, top - 18, 1, muted)
    rect(52, top, 576, 48, if selected == index: plum else: (226, 214, 217))
    rect(54, top + 2, 572, 44, if selected == index: (249, 239, 244) else: white)
    label(fields[index], 65, top + 14, 1, ink)
  if neoferret.len(composition) > 0 and neoferret.len(composition) <= fieldLimit:
    label("Componiendo: " & composition, 53, 298, 1, plum)
  else:
    label("Tab cambia de campo · Enter guarda", 53, 298, 1, muted)
  rect(52, 341, 140, 46, plum)
  label("Guardar", 94, 356, 1, white)
  if saved:
    label("Guardado en este equipo", 210, 356, 1, (38, 104, 82))
