import std/sets
import mink, mink_csv, mink_sprites

type TileMap* = object
  columns, rows, tileSize: int
  frames: seq[int]
  solids: seq[bool]

const emptyTile* = -1

proc tileColumns*(map: TileMap): int = map.columns
proc tileRows*(map: TileMap): int = map.rows

proc tileAt*(map: TileMap; column, row: int): int =
  if column < 0 or column >= map.columns or row < 0 or row >= map.rows:
    return emptyTile
  map.frames[row * map.columns + column]

proc decodeFrame(text: string; frameLimit: int): int =
  if text == "-1":
    return emptyTile
  if text.len > 0:
    var value = 0
    for ch in text:
      if ch < '0' or ch > '9':
        return -2
      value = value * 10 + ord(ch) - ord('0')
      if value >= frameLimit:
        return -2
    return value
  -2

proc parseTileMap*(source: string; sheet: SpriteSheet; tileSize: int;
                   solidFrames: openArray[int] = []): TileMap =
  let frameLimit = sheet.frameCount()
  doAssert frameLimit > 0, "Initialize the sprite sheet before loading a tile map"
  doAssert tileSize >= 1 and tileSize <= 256, "Tile size must be between 1 and 256"
  let table = parseCsv(source)
  doAssert table.ok(), "Tile map CSV: " & table.error
  let columns = table.columnCount()
  let rows = table.rowCount()
  doAssert columns > 0 and rows > 0, "Tile map must have at least one cell"
  result = TileMap(columns: columns, rows: rows, tileSize: tileSize)
  result.frames = newSeq[int](rows * columns)
  result.solids = newSeq[bool](rows * columns)
  var solid = initHashSet[int]()
  for frame in solidFrames:
    doAssert frame >= 0 and frame < frameLimit, "Solid tile frame out of range"
    solid.incl(frame)
  for row in 0 ..< rows:
    for column in 0 ..< columns:
      let frame = decodeFrame(table.cell(row, column), frameLimit)
      doAssert frame >= emptyTile, "Invalid tile at row " & $(row + 1) & ", column " & $(column + 1)
      let index = row * columns + column
      result.frames[index] = frame
      result.solids[index] = frame in solid

proc loadTileMap*(path: string; sheet: SpriteSheet; tileSize: int;
                  solidFrames: openArray[int] = []): TileMap =
  parseTileMap(mink.readText(path), sheet, tileSize, solidFrames)

proc firstTile(edge, size: float): int =
  let index = mink.toInt(edge / size)
  if mink.toFloat(index) * size > edge: index - 1 else: index

proc lastTile(edge, size: float): int =
  let index = mink.toInt(edge / size)
  if mink.toFloat(index) * size >= edge: index - 1 else: index

proc blocked*(map: TileMap; x, y, w, h: float): bool =
  let size = mink.toFloat(map.tileSize)
  let right = x + w
  let bottom = y + h
  if not (x >= 0.0 and y >= 0.0 and w > 0.0 and h > 0.0 and right > x and bottom > y and
          right <= mink.toFloat(map.columns) * size and bottom <= mink.toFloat(map.rows) * size):
    return true
  for row in firstTile(y, size) .. lastTile(bottom, size):
    for column in firstTile(x, size) .. lastTile(right, size):
      if map.solids[row * map.columns + column]:
        return true
  false

proc drawTileMap*(map: TileMap; sheet: SpriteSheet; cameraX = 0.0; cameraY = 0.0) =
  doAssert cameraX >= -1048576.0 and cameraX <= 1048576.0 and
    cameraY >= -1048576.0 and cameraY <= 1048576.0, "Tile map camera is out of range"
  if map.tileSize == 0:
    return
  let size = mink.toFloat(map.tileSize)
  let left = max(0.0, cameraX)
  let top = max(0.0, cameraY)
  let right = min(mink.toFloat(map.columns) * size, cameraX + mink.toFloat(mink.width()))
  let bottom = min(mink.toFloat(map.rows) * size, cameraY + mink.toFloat(mink.height()))
  if right <= left or bottom <= top:
    return
  for row in firstTile(top, size) .. lastTile(bottom, size):
    for column in firstTile(left, size) .. lastTile(right, size):
      let frame = map.tileAt(column, row)
      if frame != emptyTile:
        sheet.drawSprite(frame, mink.toFloat(column) * size - cameraX,
                         mink.toFloat(row) * size - cameraY, size, size)

type
  TileWorld* = object
    layers: seq[TileMap]
  TileCamera* = object
    x*, y*: float

proc initTileWorld*(layers: openArray[TileMap]): TileWorld =
  doAssert layers.len >= 1 and layers.len <= 8, "A tile world needs one to eight layers"
  let first = layers[0]
  doAssert first.tileSize > 0, "Load all tile layers before creating a world"
  for layer in layers:
    doAssert layer.columns == first.columns and layer.rows == first.rows and
      layer.tileSize == first.tileSize, "Tile layers must have matching dimensions and tile sizes"
    result.layers.add(layer)

proc layerCount*(world: TileWorld): int = world.layers.len

proc blocked*(world: TileWorld; x, y, w, h: float): bool =
  if world.layers.len == 0:
    return true
  for layer in world.layers:
    if layer.blocked(x, y, w, h):
      return true
  false

proc followTileCamera*(world: TileWorld; focusX, focusY: float;
                       viewWidth, viewHeight: int): TileCamera =
  doAssert world.layers.len > 0, "Initialize the tile world before positioning the camera"
  doAssert viewWidth > 0 and viewHeight > 0, "The camera viewport must have positive dimensions"
  let map = world.layers[0]
  let viewportW = mink.toFloat(viewWidth)
  let viewportH = mink.toFloat(viewHeight)
  let worldW = mink.toFloat(map.columns * map.tileSize)
  let worldH = mink.toFloat(map.rows * map.tileSize)
  doAssert focusX >= 0.0 and focusX <= worldW and focusY >= 0.0 and focusY <= worldH,
    "The camera focus must be inside the tile world"
  TileCamera(x: min(max(0.0, focusX - viewportW / 2.0), max(0.0, worldW - viewportW)),
             y: min(max(0.0, focusY - viewportH / 2.0), max(0.0, worldH - viewportH)))

proc drawTileLayer*(world: TileWorld; layer: int; sheet: SpriteSheet; camera: TileCamera) =
  doAssert layer >= 0 and layer < world.layers.len, "Tile layer index out of range"
  world.layers[layer].drawTileMap(sheet, camera.x, camera.y)
