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
  world: TileWorld
  x = startX
  y = startY

proc load*() =
  atlas = mink.loadSvgTexture("garden.svg", 160, 32)
  sheet = initSpriteSheet(atlas, 32, 32)
  garden = loadTileMap("garden.csv", sheet, tileSize, [1, 2])
  let canopy = loadTileMap("canopy.csv", sheet, tileSize)
  world = initTileWorld([garden, canopy])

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
  if not world.blocked(x + dx, y, playerSize, playerSize):
    x += dx
  if not world.blocked(x, y + dy, playerSize, playerSize):
    y += dy

proc draw*() =
  mink.clear(26, 33, 44, 255)
  let camera = world.followTileCamera(x + playerSize / 2.0, y + playerSize / 2.0,
                                      mink.width(), mink.height())
  world.drawTileLayer(0, sheet, camera)
  sheet.drawSprite(3, x - camera.x, y - camera.y, playerSize, playerSize)
  world.drawTileLayer(1, sheet, camera)
  let footer = mink.toFloat(mink.height() - 28)
  mink.fillRect(0.0, footer, mink.toFloat(mink.width()), 28.0, 26, 33, 44, 225)
  mink.drawText("Arrows to explore   R to reset   Esc to close",
                12.0, footer + 4.0, 1, 224, 242, 228, 255)

proc shutdown*() =
  mink.freeTexture(atlas)
