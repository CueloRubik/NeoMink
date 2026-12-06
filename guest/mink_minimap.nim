import mink, mink_tiles

type
  MinimapSpan = tuple[first, limit, top, bottom: int]
  Minimap* = object
    width, height: int
    spans: seq[MinimapSpan]
  MinimapView* = object
    x*, y*, w*, h*: float
    scale: float
    worldWidth, worldHeight: float
  MinimapRect* = tuple[x, y, w, h: float]
  MinimapColor* = tuple[r, g, b, a: int]

const
  maxColumns = 48
  maxRows = 32
  defaultGround: MinimapColor = (26, 36, 48, 230)
  defaultSolid: MinimapColor = (116, 144, 160, 255)

proc initMinimap*(world: TileWorld): Minimap =
  let columns = world.worldColumns()
  let rows = world.worldRows()
  let size = world.worldTileSize()
  doAssert columns > 0 and rows > 0 and size > 0, "A minimap needs an initialized tile world"
  result.width = columns * size
  result.height = rows * size
  let stepX = (columns + maxColumns - 1) div maxColumns
  let stepY = (rows + maxRows - 1) div maxRows
  var top = 0
  while top < rows:
    let bottom = min(rows, top + stepY)
    var start = -1
    var first = 0
    while first < columns:
      let limit = min(columns, first + stepX)
      var solid = false
      for row in top ..< bottom:
        for column in first ..< limit:
          if world.tileSolid(column, row):
            solid = true
            break
        if solid: break
      if solid and start < 0:
        start = first
      elif not solid and start >= 0:
        result.spans.add((start * size, first * size, top * size, bottom * size))
        start = -1
      first = limit
    if start >= 0:
      result.spans.add((start * size, columns * size, top * size, bottom * size))
    top = bottom

proc fitMinimap*(map: Minimap; x, y, w, h: float): MinimapView =
  doAssert map.width > 0 and map.height > 0, "Initialize the minimap before fitting it"
  doAssert w > 0.0 and h > 0.0 and w <= 4096.0 and h <= 4096.0,
    "Minimap panel dimensions must be between zero and 4096"
  let worldWidth = mink.toFloat(map.width)
  let worldHeight = mink.toFloat(map.height)
  let scale = min(w / worldWidth, h / worldHeight)
  let width = worldWidth * scale
  let height = worldHeight * scale
  MinimapView(x: x + (w - width) / 2.0, y: y + (h - height) / 2.0,
              w: width, h: height, scale: scale, worldWidth: worldWidth, worldHeight: worldHeight)

proc projectMinimapRect*(view: MinimapView; x, y, w, h: float): MinimapRect =
  if not (w > 0.0 and h > 0.0 and x + w > 0.0 and y + h > 0.0 and
          x < view.worldWidth and y < view.worldHeight):
    return
  let left = max(0.0, x)
  let top = max(0.0, y)
  let right = min(view.worldWidth, x + w)
  let bottom = min(view.worldHeight, y + h)
  (view.x + left * view.scale, view.y + top * view.scale,
   (right - left) * view.scale, (bottom - top) * view.scale)

proc drawMinimap*(map: Minimap; view: MinimapView; ground = defaultGround; solid = defaultSolid) =
  doAssert view.worldWidth == mink.toFloat(map.width) and
    view.worldHeight == mink.toFloat(map.height), "Minimap view dimensions do not match"
  mink.fillRect(view.x, view.y, view.w, view.h, ground.r, ground.g, ground.b, ground.a)
  for span in map.spans:
    mink.fillRect(view.x + mink.toFloat(span.first) * view.scale,
                  view.y + mink.toFloat(span.top) * view.scale,
                  mink.toFloat(span.limit - span.first) * view.scale,
                  mink.toFloat(span.bottom - span.top) * view.scale,
                  solid.r, solid.g, solid.b, solid.a)
