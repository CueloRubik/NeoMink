import neoferret

type Color = tuple[r, g, b: int]

const
  names = ["Planeacion", "Implementacion", "Revision"]
  accents: array[3, Color] = [(141, 194, 249), (178, 155, 238), (111, 220, 180)]
  target = 12
  rowTop = 164.0
  rowPitch = 92.0
  limit = 999

var totals: array[3, int]
var selection = 0
var statusTime = 0.0
var pendingDelta = 0

proc restore() =
  let data = neoferret.loadState()
  var counters: array[3, int]
  var item = 0
  var digits = 0
  for ch in data:
    if ch == ',' and item < 2 and digits > 0:
      inc item
      digits = 0
    elif ch >= '0' and ch <= '9' and digits < 3:
      counters[item] = counters[item] * 10 + ord(ch) - ord('0')
      inc digits
    else:
      return
  if item == 2 and digits > 0:
    totals = counters

proc load*() =
  doAssert neoferret.isApplication()
  restore()
  neoferret.log("Cuaderno de avance listo. Elige una fila o usa arriba y abajo. Suma con espacio.")

proc keyPressed*(key: string) =
  case key
  of "escape": neoferret.quit()
  of "up": selection = (selection + 2) mod 3
  of "down": selection = (selection + 1) mod 3
  of "space", "right": inc pendingDelta
  of "left": dec pendingDelta
  else: discard

proc within(x, y, left, top, w, h: float): bool =
  return x >= left and x < left + w and y >= top and y < top + h

proc update*(dt: float) =
  statusTime = max(0.0, statusTime - dt)
  if neoferret.mousePressed("left") and neoferret.mouseInside():
    let x = neoferret.mouseX()
    let y = neoferret.mouseY()
    for index in 0..<3:
      let top = rowTop + neoferret.toFloat(index) * rowPitch
      if within(x, y, 40.0, top, 640.0, 76.0):
        selection = index
        if within(x, y, 602.0, top + 15.0, 50.0, 44.0):
          inc pendingDelta
        elif within(x, y, 540.0, top + 15.0, 50.0, 44.0):
          dec pendingDelta
        break

  if pendingDelta != 0:
    let updated = min(limit, max(0, totals[selection] + pendingDelta))
    pendingDelta = 0
    if updated != totals[selection]:
      totals[selection] = updated
      neoferret.saveState($totals[0] & "," & $totals[1] & "," & $totals[2])
      statusTime = 1.6

proc rect(x, y, w, h: float; c: Color) =
  neoferret.fillRect(x, y, w, h, c.r, c.g, c.b, 255)

proc label(text: string; x, y: float; scale: int; c: Color) =
  neoferret.drawText(text, x, y, scale, c.r, c.g, c.b, 255)

proc draw*() =
  neoferret.clear(18, 23, 36, 255)
  label("CUADERNO DE AVANCE", 40.0, 36.0, 3, (232, 235, 250))
  label("Registra sesiones en cada etapa del proyecto.", 40.0, 82.0, 1, (160, 175, 204))
  label("Etapa", 56.0, 135.0, 1, (160, 175, 204))
  label("Meta: 12 sesiones", 322.0, 135.0, 1, (160, 175, 204))
  label("Sesiones", 452.0, 135.0, 1, (160, 175, 204))

  for index in 0..<3:
    let y = rowTop + neoferret.toFloat(index) * rowPitch
    rect(40.0, y, 640.0, 76.0, if index == selection: (41, 50, 72) else: (29, 37, 55))
    rect(40.0, y, 4.0, 76.0, accents[index])
    label(names[index], 56.0, y + 25.0, 2, (225, 233, 249))
    rect(322.0, y + 35.0, 115.0, 6.0, (62, 72, 97))
    rect(322.0, y + 35.0, 115.0 * neoferret.toFloat(min(target, totals[index])) / 12.0,
         6.0, accents[index])
    label($totals[index], 458.0, y + 25.0, 2, accents[index])
    rect(540.0, y + 15.0, 50.0, 44.0, (55, 65, 90))
    rect(602.0, y + 15.0, 50.0, 44.0, (68, 83, 116))
    label("-", 557.0, y + 29.0, 2, (229, 234, 250))
    label("+", 619.0, y + 29.0, 2, (229, 234, 250))

  label("Flechas eligen  |  Espacio suma  |  Esc cierra", 40.0, 464.0, 1, (160, 175, 204))
  if statusTime > 0.0:
    label("Guardado", 611.0, 464.0, 1, (111, 220, 180))
