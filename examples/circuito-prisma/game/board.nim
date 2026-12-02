const
  columns* = 16
  rows* = 10

type
  Cell* = tuple[x, y: int]
  Drone* = object
    position*, velocity*: Cell
  Board* = object
    walls*: array[rows, array[columns, bool]]
    start*, goal*: Cell
    shards*: seq[Cell]
    drones*: seq[Drone]

proc translated*(cell, delta: Cell): Cell =
  (cell.x + delta.x, cell.y + delta.y)

proc blocked*(board: Board; cell: Cell): bool =
  cell.x notin 0..<columns or cell.y notin 0..<rows or
    board.walls[cell.y][cell.x]

proc decodeBoard*(source: string): Board =
  var lines: seq[string]
  var line = ""
  for symbol in source:
    if symbol == '\n':
      lines.add(line)
      line = ""
    elif symbol != '\r':
      line.add(symbol)
  if line.len > 0:
    lines.add(line)
  doAssert lines.len == rows, "El mapa debe tener 10 filas"
  var starts = 0
  var goals = 0
  for y, line in lines:
    doAssert line.len == columns, "El mapa debe tener 16 columnas"
    for x, symbol in line:
      let position: Cell = (x, y)
      case symbol
      of '#': result.walls[y][x] = true
      of '.': discard
      of 'P':
        inc starts
        result.start = position
      of 'E':
        inc goals
        result.goal = position
      of '*': result.shards.add(position)
      of 'H': result.drones.add(Drone(position: position, velocity: (1, 0)))
      of 'V': result.drones.add(Drone(position: position, velocity: (0, 1)))
      else: doAssert false, "Símbolo de mapa inválido"
  doAssert starts == 1 and goals == 1 and result.shards.len > 0
