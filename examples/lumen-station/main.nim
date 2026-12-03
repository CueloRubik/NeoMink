import neomink

const
  cols = 16
  rows = 10
  tile = 40.0
  maps = ["sector1.txt", "sector2.txt"]
  backgrounds = ["background1.bmp", "background2.bmp"]

type Cell = tuple[x, y: int]
var
  board: array[rows, array[cols, char]]
  player: Cell
  sector, remaining, moves = 0
  paused, completed, pendingSector, resetRequested = false
  pilot, beacon, gate, floor, wall, background = neomink.noTexture

proc enterSector() =
  if background != neomink.noTexture:
    neomink.freeTexture(background)
  background = neomink.loadTexture(backgrounds[sector])
  let source = neomink.readText(maps[sector])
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
  pilot = neomink.loadTexture("pilot.bmp")
  beacon = neomink.loadTexture("beacon.bmp")
  gate = neomink.loadTexture("exit.bmp")
  floor = neomink.loadTexture("floor.bmp")
  wall = neomink.loadTexture("wall.bmp")
  doAssert neomink.textureWidth(pilot) == neomink.textureHeight(pilot)
  enterSector()
  neomink.log("Lumen Station is ready. Arrows move, P pauses, and R restarts.")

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
  of "escape": neomink.quit()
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
      neomink.log("Delivery complete. Press R to return to the first sector.")
    else:
      inc sector
      enterSector()

proc sprite(texture: neomink.Texture; x, y: int; inset: float) =
  let size = tile - inset * 2.0
  neomink.drawTexture(texture, 40.0 + tile * neomink.toFloat(x) + inset,
                       78.0 + tile * neomink.toFloat(y) + inset, size, size)

proc draw*() =
  neomink.clear(19, 19, 34, 255)
  neomink.drawTexture(background, 0.0, 0.0, neomink.toFloat(neomink.width()),
                       neomink.toFloat(neomink.height()))
  for y in 0..<rows:
    for x in 0..<cols:
      sprite(if board[y][x] == '#': wall else: floor, x, y, 0.5)
      case board[y][x]
      of '*': sprite(beacon, x, y, 7.0)
      of 'E':
        if remaining == 0: sprite(gate, x, y, 5.0)
        else: neomink.fillRect(48.0 + tile * neomink.toFloat(x),
                                 86.0 + tile * neomink.toFloat(y), 24.0, 24.0, 58, 75, 93, 255)
      else: discard
  sprite(pilot, player.x, player.y, 4.0)
  for index in 0..sector:
    neomink.drawTexture(gate, 41.0 + 34.0 * neomink.toFloat(index), 26.0, 28.0, 28.0)
  for index in 0..<remaining:
    neomink.drawTexture(beacon, 552.0 + 35.0 * neomink.toFloat(index), 26.0, 28.0, 28.0)
  neomink.fillRect(320.0, 39.0, min(160.0, neomink.toFloat(moves) * 2.0), 5.0, 145, 125, 208, 255)
  if paused or completed:
    neomink.fillRect(255.0, 187.0, 210.0, 150.0, 18, 20, 37, 240)
    let badge = if completed: gate else: pilot
    neomink.drawTexture(badge, 323.0, 225.0, 74.0, 74.0)

proc shutdown*() =
  neomink.freeTexture(background)
  neomink.freeTexture(wall)
  neomink.freeTexture(floor)
  neomink.freeTexture(gate)
  neomink.freeTexture(beacon)
  neomink.freeTexture(pilot)
