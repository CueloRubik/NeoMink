import neoferret, neoferret_ui

const
  names = ["Planeación", "Implementación", "Revisión"]
  accents: array[3, Color] = [(50, 106, 187), (97, 75, 166), (33, 120, 94)]
  target = 12
  rowTop = 164.0
  rowPitch = 92.0
  limit = 999

var totals: array[3, int]
var selection = 0
var statusTime = 0.0
var pendingDelta = 0
var minusButtons, plusButtons: array[3, Button]

proc rowButton(index, x: int): Bounds =
  (x, 179 + index * 92, 50, 44)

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
  for index in 0..<3:
    minusButtons[index] = initButton(rowButton(index, 540), "−")
    plusButtons[index] = initButton(rowButton(index, 602), "+")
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
        if plusButtons[index].clicked():
          inc pendingDelta
        elif minusButtons[index].clicked():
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
  neoferret.clear(245, 247, 251, 255)
  label("Cuaderno de avance", 40.0, 26.0, 3, (31, 39, 58))
  label("Registro de sesiones por etapa del proyecto", 42.0, 79.0, 1, (82, 94, 117))
  label("ETAPA", 56.0, 132.0, 1, (82, 94, 117))
  label("META DE SESIONES", 322.0, 132.0, 1, (82, 94, 117))
  label("TOTAL", 451.0, 132.0, 1, (82, 94, 117))

  for index in 0..<3:
    let y = rowTop + neoferret.toFloat(index) * rowPitch
    rect(40.0, y, 640.0, 76.0, if index == selection: (235, 234, 249) else: (255, 255, 255))
    rect(40.0, y, 3.0, 76.0, accents[index])
    label(names[index], 56.0, y + 21.0, 2, (31, 39, 58))
    rect(322.0, y + 35.0, 109.0, 5.0, (199, 205, 221))
    rect(322.0, y + 35.0, 109.0 * neoferret.toFloat(min(target, totals[index])) / 12.0,
         5.0, accents[index])
    label($totals[index], 458.0, y + 21.0, 2, (31, 39, 58))
    drawButton(minusButtons[index])
    drawButton(plusButtons[index], primary = true)

  label("Flechas para elegir  |  Espacio para sumar  |  Esc para cerrar", 40.0, 459.0, 1, (82, 94, 117))
  if statusTime > 0.0:
    label("Guardado", 612.0, 459.0, 1, (33, 120, 94))
