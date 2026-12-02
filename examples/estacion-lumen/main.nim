import neoferret

const
  cols = 16
  rows = 10
  tile = 40.0
  maps = ["sector1.txt", "sector2.txt"]
  backgrounds = ["fondo1.bmp", "fondo2.bmp"]

type Cell = tuple[x, y: int]
var
  board: array[rows, array[cols, char]]
  player: Cell
  sector, remaining, moves = 0
  paused, completed, pendingSector, resetRequested = false
  pilot, beacon, gate, floor, wall, background = neoferret.noTexture

proc enterSector() =
  if background != neoferret.noTexture:
    neoferret.freeTexture(background)
  background = neoferret.loadTexture(backgrounds[sector])
  let source = neoferret.readText(maps[sector])
  var column = 0
  var row = 0
  remaining = 0
  for ch in source:
    if ch == '\n':
      doAssert column == cols
      inc row
      column = 0
    elif ch != '\r':
      doAssert row < rows and column < cols
      board[row][column] = ch
      if ch == 'P':
        player = (column, row)
      if ch == '*':
        inc remaining
      inc column
  doAssert row == rows and remaining > 0

proc load*() =
  pilot = neoferret.loadTexture("piloto.bmp")
  beacon = neoferret.loadTexture("baliza.bmp")
  gate = neoferret.loadTexture("salida.bmp")
  floor = neoferret.loadTexture("suelo.bmp")
  wall = neoferret.loadTexture("muro.bmp")
  doAssert neoferret.textureWidth(pilot) == neoferret.textureHeight(pilot)
  enterSector()
  neoferret.log("Estación Lumen lista. Flechas para moverte, P para pausar, R para reiniciar.")

proc move(dx, dy: int) =
  let next = (x: player.x + dx, y: player.y + dy)
  if next.x notin 0..<cols or next.y notin 0..<rows or board[next.y][next.x] == '#':
    return
  inc moves
  player = next
  case board[next.y][next.x]
  of '*':
    board[next.y][next.x] = '.'
    dec remaining
  of 'E':
    if remaining == 0:
      pendingSector = true
  else: discard

proc keyPressed*(key: string) =
  case key
  of "escape": neoferret.quit()
  of "p": paused = not paused
  of "r": resetRequested = true
  else:
    if not paused and not completed and not pendingSector:
      case key
      of "left": move(-1, 0)
      of "right": move(1, 0)
      of "up": move(0, -1)
      of "down": move(0, 1)
      else: discard

proc update*(dt: float) =
  if resetRequested:
    sector = 0
    moves = 0
    paused = false
    completed = false
    pendingSector = false
    resetRequested = false
    enterSector()
  elif pendingSector:
    pendingSector = false
    if sector + 1 == maps.len:
      completed = true
      neoferret.log("Entrega completa. Pulsa R para volver al primer sector.")
    else:
      inc sector
      enterSector()

proc sprite(texture: neoferret.Texture; x, y: int; inset: float) =
  let size = tile - inset * 2.0
  neoferret.drawTexture(texture, 40.0 + tile * neoferret.toFloat(x) + inset,
                       78.0 + tile * neoferret.toFloat(y) + inset, size, size)

proc draw*() =
  neoferret.clear(19, 19, 34, 255)
  neoferret.drawTexture(background, 0.0, 0.0, neoferret.toFloat(neoferret.width()),
                       neoferret.toFloat(neoferret.height()))
  for y in 0..<rows:
    for x in 0..<cols:
      sprite(if board[y][x] == '#': wall else: floor, x, y, 0.5)
      case board[y][x]
      of '*': sprite(beacon, x, y, 7.0)
      of 'E':
        if remaining == 0: sprite(gate, x, y, 5.0)
        else: neoferret.fillRect(48.0 + tile * neoferret.toFloat(x),
                                 86.0 + tile * neoferret.toFloat(y), 24.0, 24.0, 58, 75, 93, 255)
      else: discard
  sprite(pilot, player.x, player.y, 4.0)
  for index in 0..sector:
    neoferret.drawTexture(gate, 41.0 + 34.0 * neoferret.toFloat(index), 26.0, 28.0, 28.0)
  for index in 0..<remaining:
    neoferret.drawTexture(beacon, 552.0 + 35.0 * neoferret.toFloat(index), 26.0, 28.0, 28.0)
  neoferret.fillRect(320.0, 39.0, min(160.0, neoferret.toFloat(moves) * 2.0), 5.0, 145, 125, 208, 255)
  if paused or completed:
    neoferret.fillRect(255.0, 187.0, 210.0, 150.0, 18, 20, 37, 240)
    let badge = if completed: gate else: pilot
    neoferret.drawTexture(badge, 323.0, 225.0, 74.0, 74.0)

proc shutdown*() =
  neoferret.freeTexture(background)
  neoferret.freeTexture(wall)
  neoferret.freeTexture(floor)
  neoferret.freeTexture(gate)
  neoferret.freeTexture(beacon)
  neoferret.freeTexture(pilot)
