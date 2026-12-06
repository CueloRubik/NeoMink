import std/math
import mink, mink_sprites, mink_tiles, mink_zones, mink_input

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
  controls: ActionMap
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
  controls = loadActions("controls.csv")
  for action in ["left", "right", "up", "down", "reset", "quit"]:
    doAssert controls.hasAction(action), "Missing action: " & action

proc resetRoute() =
  x = startX
  y = startY
  visited = 0
  tracker.resetZones()

proc update*(dt: float) =
  controls.updateActions()
  if controls.actionDown("quit"):
    mink.quit()
    return
  if controls.actionPressed("reset"):
    resetRoute()
  let dx = controls.actionValue("right") - controls.actionValue("left")
  let dy = controls.actionValue("down") - controls.actionValue("up")
  let step = 160.0 * dt / max(1.0, sqrt(dx * dx + dy * dy))
  let next = world.moveTileRect(x, y, playerSize, playerSize, dx * step, dy * step)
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
  mink.drawText(status & "    Arrows / Stick    R / South",
                12.0, footer + 4.0, 1, 224, 242, 228, 255)

proc shutdown*() =
  mink.freeTexture(marker)
  mink.freeTexture(atlas)
