import mink, mink_sprites, mink_tiles

const
  tileSize = 40
  playerSize = 24.0
  startX = 48.0
  startY = 48.0

var
  atlas: mink.Texture
  sheet: SpriteSheet
  garden: TileMap
  x = startX
  y = startY

proc load*() =
  atlas = mink.loadSvgTexture("garden.svg", 128, 32)
  sheet = initSpriteSheet(atlas, 32, 32)
  garden = loadTileMap("garden.csv", sheet, tileSize, [1, 2])

proc update*(dt: float) =
  if mink.keyDown("escape"):
    mink.quit()
  if mink.keyDown("r"):
    x = startX
    y = startY
  let step = 160.0 * min(dt, 0.1)
  var dx, dy: float
  if mink.keyDown("left"): dx -= step
  if mink.keyDown("right"): dx += step
  if mink.keyDown("up"): dy -= step
  if mink.keyDown("down"): dy += step
  if dx != 0.0 and dy != 0.0:
    dx *= 0.70710678118
    dy *= 0.70710678118
  if not garden.blocked(x + dx, y, playerSize, playerSize):
    x += dx
  if not garden.blocked(x, y + dy, playerSize, playerSize):
    y += dy

proc draw*() =
  mink.clear(26, 33, 44, 255)
  garden.drawTileMap(sheet)
  sheet.drawSprite(3, x, y, playerSize, playerSize)
  mink.drawText("Arrows to explore    R to reset    Esc to close",
                18.0, 298.0, 1, 224, 242, 228, 255)

proc shutdown*() =
  mink.freeTexture(atlas)
