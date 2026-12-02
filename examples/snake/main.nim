import neoferret

const
  columns = 24
  rows = 18
  tile = 24.0
  segments = ["1111110", "0110000", "1101101", "1111001", "0110011",
              "1011011", "1011111", "1110000", "1111111", "1111011"]

type
  Cell = tuple[x, y: int]
  Color = tuple[r, g, b: int]

var
  body: seq[Cell]
  heading, pending, food: Cell
  score, record, seed = 0
  elapsed = 0.0
  paused, ended, won = false

proc blocked(cell: Cell): bool =
  if score >= 5 and cell.x == 8 and cell.y in 4..7:
    return true
  score >= 10 and cell.x == 16 and cell.y in 10..13

proc advanceSeed(): int =
  seed = (seed * 48271) mod 2147483647
  seed

proc placeFood() =
  let start = advanceSeed() mod (columns * rows)
  for offset in 0..<(columns * rows):
    let index = (start + offset) mod (columns * rows)
    let candidate: Cell = (index mod columns, index div columns)
    if candidate notin body and not blocked(candidate):
      food = candidate
      return
  won = true
  ended = true

proc reset() =
  body = @[(10, 9), (9, 9), (8, 9), (7, 9)]
  heading = (1, 0)
  pending = heading
  if seed == 0:
    seed = 731
  score = 0
  elapsed = 0.0
  paused = false
  ended = false
  won = false
  placeFood()

proc lose() =
  ended = true
  neoferret.log("Fin de la partida. Pulsa R para reiniciar.")

proc step() =
  heading = pending
  let head = body[0]
  let target: Cell = (head.x + heading.x, head.y + heading.y)
  if target.x notin 0..<columns or target.y notin 0..<rows or blocked(target):
    lose()
    return
  let grows = target == food
  let checked = if grows: body.len else: body.len - 1
  for index in 0..<checked:
    if body[index] == target:
      lose()
      return
  body.insert(target, 0)
  if grows:
    inc score
    record = max(record, score)
    # An obstacle can appear at a threshold. Existing segments can move away.
    placeFood()
  else:
    body.setLen(body.len - 1)

proc turn(direction: Cell) =
  if pending == heading and direction != (-heading.x, -heading.y):
    pending = direction

proc load*() =
  reset()
  neoferret.log("Snake Brasa listo. Flechas: mover. P: pausa. R: reiniciar. Escape: salir.")

proc keyPressed*(key: string) =
  case key
  of "escape": neoferret.quit()
  of "r": reset()
  of "p":
    if not ended:
      paused = not paused
  of "left":
    if not paused and not ended: turn((-1, 0))
  of "right":
    if not paused and not ended: turn((1, 0))
  of "up":
    if not paused and not ended: turn((0, -1))
  of "down":
    if not paused and not ended: turn((0, 1))
  else: discard

proc update*(dt: float) =
  if paused or ended:
    return
  elapsed += dt
  let period = max(0.07, 0.23 - neoferret.toFloat(score) * 0.012)
  while elapsed >= period and not ended:
    elapsed -= period
    step()

proc rect(x, y, w, h: float; color: Color; alpha = 255) =
  neoferret.fillRect(x, y, w, h, color.r, color.g, color.b, alpha)

proc drawCell(cell: Cell; inset: float; color: Color) =
  rect(32.0 + tile * neoferret.toFloat(cell.x) + inset,
       84.0 + tile * neoferret.toFloat(cell.y) + inset,
       tile - inset * 2.0, tile - inset * 2.0, color)

proc digit(value: int; x, y: float; color: Color) =
  const shape = [(3.0, 0.0, 12.0, 3.0), (15.0, 3.0, 3.0, 12.0),
                 (15.0, 18.0, 3.0, 12.0), (3.0, 30.0, 12.0, 3.0),
                 (0.0, 18.0, 3.0, 12.0), (0.0, 3.0, 3.0, 12.0),
                 (3.0, 15.0, 12.0, 3.0)]
  for index in 0..6:
    if segments[value][index] == '1':
      let bar = shape[index]
      rect(x + bar[0], y + bar[1], bar[2], bar[3], color)

proc counter(value: int; x: float; color: Color) =
  digit((value div 100) mod 10, x, 26.0, color)
  digit((value div 10) mod 10, x + 24.0, 26.0, color)
  digit(value mod 10, x + 48.0, 26.0, color)

proc draw*() =
  neoferret.clear(19, 26, 34, 255)
  counter(score, 44.0, (255, 183, 101))
  counter(record, 530.0, (135, 187, 164))
  rect(286.0, 38.0, 68.0, 9.0, (236, 126, 68))
  for y in 0..<rows:
    for x in 0..<columns:
      let cell: Cell = (x, y)
      let background = if (x + y) mod 2 == 0: (34, 45, 55) else: (29, 39, 49)
      drawCell(cell, 0.5, background)
      if blocked(cell):
        drawCell(cell, 2.0, (101, 88, 83))
  if not won:
    drawCell(food, 4.0, (239, 128, 64))
    drawCell(food, 8.0, (255, 206, 124))
  for index, cell in body:
    let tone = if index == 0: (200, 245, 176) else: (108, 184, 140)
    drawCell(cell, 2.0, tone)
  if paused or ended:
    rect(253.0, 228.0, 134.0, 122.0, (16, 23, 31), 242)
    if paused:
      rect(298.0, 260.0, 13.0, 55.0, (253, 190, 110))
      rect(329.0, 260.0, 13.0, 55.0, (253, 190, 110))
    else:
      let tone = if won: (153, 228, 169) else: (239, 111, 75)
      rect(288.0, 271.0, 64.0, 8.0, tone)
      rect(288.0, 298.0, 64.0, 8.0, tone)
