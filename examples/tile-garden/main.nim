import mink, mink_sprites, mink_tiles, mink_zones

const
  tileSize = 40
  playerSize = 24.0
  startX = 48.0
  startY = 48.0

var
  atlas, marker: mink.Texture
  sheet: SpriteSheet
  garden: TileMap
  world: TileWorld
  checkpoints: ZoneMap
  tracker: ZoneTracker
  visited = 0
  x = startX
  y = startY

proc load*() =
  atlas = mink.loadSvgTexture("garden.svg", 160, 32)
  sheet = initSpriteSheet(atlas, 32, 32)
  garden = loadTileMap("garden.csv", sheet, tileSize, [1, 2])
  let canopy = loadTileMap("canopy.csv", sheet, tileSize)
  world = initTileWorld([garden, canopy])
  marker = mink.loadSvgTexture("checkpoint.svg", 32, 32)
  checkpoints = loadZones("checkpoints.csv")
  tracker = initZoneTracker(checkpoints)

proc keyPressed*(key: string) =
  if key == "r":
    x = startX
    y = startY
    visited = 0
    tracker.resetZones()

proc update*(dt: float) =
  if mink.keyDown("escape"):
    mink.quit()
  let step = 160.0 * dt
  var dx, dy: float
  if mink.keyDown("left"): dx -= step
  if mink.keyDown("right"): dx += step
  if mink.keyDown("up"): dy -= step
  if mink.keyDown("down"): dy += step
  if dx != 0.0 and dy != 0.0:
    dx *= 0.70710678118
    dy *= 0.70710678118
  let next = world.moveTileRect(x, y, playerSize, playerSize, dx, dy)
  x = next.x
  y = next.y
  for event in tracker.sampleZones(x, y, playerSize, playerSize):
    if event.kind == zoneEntered and visited < checkpoints.zoneCount() and
        event.id == checkpoints.zoneAt(visited).id:
      inc visited

proc draw*() =
  mink.clear(26, 33, 44, 255)
  let camera = world.followTileCamera(x + playerSize / 2.0, y + playerSize / 2.0,
                                      mink.width(), mink.height())
  world.drawTileLayer(0, sheet, camera)
  if visited < checkpoints.zoneCount():
    let zone = checkpoints.zoneAt(visited)
    mink.drawTexture(marker, mink.toFloat(zone.x) + 6.0 - camera.x,
                     mink.toFloat(zone.y) + 6.0 - camera.y, 24.0, 24.0)
  sheet.drawSprite(3, x - camera.x, y - camera.y, playerSize, playerSize)
  world.drawTileLayer(1, sheet, camera)
  let footer = mink.toFloat(mink.height() - 28)
  mink.fillRect(0.0, footer, mink.toFloat(mink.width()), 28.0, 26, 33, 44, 225)
  let status = if visited == checkpoints.zoneCount(): "Route complete"
               else: "Checkpoints " & $visited & "/" & $checkpoints.zoneCount()
  mink.drawText(status & "    Arrows to move    R to reset",
                12.0, footer + 4.0, 1, 224, 242, 228, 255)

proc shutdown*() =
  mink.freeTexture(marker)
  mink.freeTexture(atlas)
