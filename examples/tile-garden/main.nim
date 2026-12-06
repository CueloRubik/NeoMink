import std/math
import mink, mink_sprites, mink_tiles, mink_zones, mink_input, mink_timing, mink_replay
import mink_minimap, mink_ui
import routes

const
  tileSize = 40
  playerSize = 24.0
  startX = 48.0
  startY = 48.0
  courseName = ["Garden", "Canal"]
  coursePath = ["checkpoints.csv", "canal.csv"]
  pauseItems = ["Resume", "Restart course", "Switch course", "Display settings", "Exit Tile Garden"]

var
  atlas, marker, echoMarker, pauseEmblem: mink.Texture
  pauseMenu, displayMenu: MenuList
  inDisplayMenu = false
  paused = false
  sheet: SpriteSheet
  garden: TileMap
  world: TileWorld
  overview: Minimap
  display: DisplayOptions
  course: Course
  courseZones: array[Course, ZoneMap]
  checkpoints: ZoneMap
  tracker: ZoneTracker
  controls: ActionMap
  visited = 0
  timer: RunTimer
  attemptStarted = false
  best = 0
  bestSplits, attemptSplits: seq[int]
  splitDelta = 0
  hasSplitDelta = false
  ghost, recording: ReplayTrack
  x = startX
  y = startY

proc resetRoute() =
  x = startX
  y = startY
  visited = 0
  tracker.resetZones()
  timer = RunTimer()
  recording = ReplayTrack()
  attemptSplits = @[]
  hasSplitDelta = false
  attemptStarted = false

proc selectCourse(selected: Course) =
  course = selected
  checkpoints = courseZones[course]
  tracker = initZoneTracker(checkpoints)
  let progress = parseGardenSave(mink.loadState())
  let saved = progress.records[course]
  bestSplits = progress.splits[course]
  best = saved.time
  ghost = saved.track
  resetRoute()

proc refreshDisplayMenu() =
  displayMenu.setMenuCaption(0, (if display.minimap: "Minimap: on" else: "Minimap: off"))
  displayMenu.setMenuCaption(1, (if display.ghost: "Ghost: on" else: "Ghost: off"))

proc load*() =
  atlas = mink.loadSvgTexture("garden.svg", 160, 32)
  sheet = initSpriteSheet(atlas, 32, 32)
  garden = loadTileMap("garden.csv", sheet, tileSize, [1, 2])
  let canopy = loadTileMap("canopy.csv", sheet, tileSize)
  world = initTileWorld([garden, canopy])
  overview = initMinimap(world)
  marker = mink.loadSvgTexture("checkpoint.svg", 32, 32)
  echoMarker = mink.loadSvgTexture("ghost.svg", 32, 32)
  pauseEmblem = mink.loadSvgTexture("pause.svg", 40, 40)
  pauseMenu = initMenuList((88, 74, 184, 133), pauseItems, 23, 4)
  displayMenu = initMenuList((88, 74, 184, 133), ["Minimap", "Ghost", "Back"], 23, 4)
  display = parseGardenSave(mink.loadState()).display
  refreshDisplayMenu()
  for option in Course:
    courseZones[option] = loadZones(coursePath[ord(option)])
    doAssert courseZones[option].zoneCount() > 0, "A course needs checkpoints"
  selectCourse(gardenCourse)
  controls = loadActions("controls.csv")
  for action in ["left", "right", "up", "down", "reset", "quit", "course", "minimap", "pause", "confirm"]:
    doAssert controls.hasAction(action), "Missing action: " & action

proc nextCourse() =
  selectCourse(if course == gardenCourse: canalCourse else: gardenCourse)

proc activatePauseItem(item: int) =
  case item
  of 0: paused = false
  of 1:
    resetRoute()
    paused = false
  of 2:
    nextCourse()
    paused = false
  of 3: inDisplayMenu = true
  of 4: mink.quit()
  else: discard

proc saveDisplay() =
  var saved = parseGardenSave(mink.loadState())
  saved.display = display
  mink.saveState(formatGardenSave(saved))
  refreshDisplayMenu()

proc activateDisplayItem(item: int) =
  case item
  of 0:
    display.minimap = not display.minimap
    saveDisplay()
  of 1:
    display.ghost = not display.ghost
    saveDisplay()
  of 2: inDisplayMenu = false
  else: discard

proc updateMenu(menu: var MenuList): int =
  if controls.actionPressed("up"):
    menu.moveMenu(backwards = true)
  elif controls.actionPressed("down"):
    menu.moveMenu()
  let clicked = menu.clickMenu()
  if clicked >= 0:
    return clicked
  if controls.actionPressed("confirm"):
    return menu.menuSelection()
  -1

proc update*(dt: float) =
  controls.updateActions()
  if controls.actionPressed("pause"):
    paused = not paused
    inDisplayMenu = false
    return
  if controls.actionPressed("quit"):
    if inDisplayMenu: inDisplayMenu = false
    elif paused: paused = false
    else: mink.quit()
    return
  if paused:
    if inDisplayMenu:
      activateDisplayItem(updateMenu(displayMenu))
    else:
      activatePauseItem(updateMenu(pauseMenu))
    return
  if controls.actionPressed("course"):
    nextCourse()
    return
  if controls.actionPressed("reset"):
    resetRoute()
  if controls.actionPressed("minimap"):
    activateDisplayItem(0)
  let dx = controls.actionValue("right") - controls.actionValue("left")
  let dy = controls.actionValue("down") - controls.actionValue("up")
  let step = 160.0 * dt / max(1.0, sqrt(dx * dx + dy * dy))
  let next = world.moveTileRect(x, y, playerSize, playerSize, dx * step, dy * step)
  if not attemptStarted and (x != next.x or y != next.y):
    timer.startRun()
    recording.recordReplayPoint(0, x, y)
    attemptStarted = true
  timer.advanceRun(dt)
  x = next.x
  y = next.y
  if attemptStarted and visited < checkpoints.zoneCount():
    recording.recordReplayPoint(timer.runMillis(), x, y)
  for event in tracker.sampleZones(x, y, playerSize, playerSize):
    if event.kind == zoneEntered and visited < checkpoints.zoneCount() and
        event.id == checkpoints.zoneAt(visited).id:
      let split = timer.runMillis()
      attemptSplits.add(split)
      if bestSplits.len == checkpoints.zoneCount():
        splitDelta = split - bestSplits[visited]
        hasSplitDelta = true
      inc visited
      if visited == checkpoints.zoneCount():
        timer.stopRun()
        let elapsed = split
        if elapsed > 0:
          var progress = parseGardenSave(mink.loadState())
          let saved = progress.records[course]
          if saved.time > 0 and (best == 0 or saved.time < best):
            best = saved.time
            ghost = saved.track
            bestSplits = progress.splits[course]
          if best == 0 or elapsed < best:
            recording.recordReplayPoint(elapsed, x, y, final = true)
            progress.records[course] = ReplayRecord(time: elapsed, track: recording)
            progress.splits[course] = attemptSplits
            mink.saveState(formatGardenSave(progress))
            bestSplits = attemptSplits
            best = elapsed
            ghost = recording

proc drawOverview(camera: TileCamera; ghostVisible: bool; ghostPosition: ReplayPosition) =
  let view = overview.fitMinimap(mink.toFloat(mink.width() - 128), 8.0, 120.0, 82.0)
  mink.fillRect(view.x - 2.0, view.y - 2.0, view.w + 4.0, view.h + 4.0, 18, 30, 40, 240)
  overview.drawMinimap(view)
  let viewport = view.projectMinimapRect(camera.x, camera.y, mink.toFloat(mink.width()),
                                        mink.toFloat(mink.height()))
  const border = 1.0
  mink.fillRect(viewport.x, viewport.y, viewport.w, border, 225, 245, 235, 170)
  mink.fillRect(viewport.x, viewport.y + viewport.h - border, viewport.w, border, 225, 245, 235, 170)
  mink.fillRect(viewport.x, viewport.y, border, viewport.h, 225, 245, 235, 170)
  mink.fillRect(viewport.x + viewport.w - border, viewport.y, border, viewport.h, 225, 245, 235, 170)
  if visited < checkpoints.zoneCount():
    let zone = checkpoints.zoneAt(visited)
    let area = view.projectMinimapRect(mink.toFloat(zone.x), mink.toFloat(zone.y),
                                      mink.toFloat(zone.w), mink.toFloat(zone.h))
    if area.w > 0.0 and area.h > 0.0:
      mink.drawTexture(marker, area.x, area.y, area.w, area.h)
  if ghostVisible:
    let area = view.projectMinimapRect(ghostPosition.x, ghostPosition.y, playerSize, playerSize)
    if area.w > 0.0 and area.h > 0.0:
      mink.drawTexture(echoMarker, area.x, area.y, area.w, area.h)
  let player = view.projectMinimapRect(x, y, playerSize, playerSize)
  sheet.drawSprite(3, player.x, player.y, player.w, player.h)

proc draw*() =
  mink.clear(26, 33, 44, 255)
  let camera = world.followTileCamera(x + playerSize / 2.0, y + playerSize / 2.0,
                                      mink.width(), mink.height())
  world.drawTileLayer(0, sheet, camera)
  if visited < checkpoints.zoneCount():
    let zone = checkpoints.zoneAt(visited)
    mink.drawTexture(marker, mink.toFloat(zone.x) + 6.0 - camera.x,
                     mink.toFloat(zone.y) + 6.0 - camera.y, 24.0, 24.0)
  let ghostVisible = display.ghost and attemptStarted and visited < checkpoints.zoneCount() and ghost.replayPointCount() > 0
  var ghostPosition: ReplayPosition
  if ghostVisible:
    ghostPosition = ghost.positionAt(timer.runMillis())
    mink.drawTexture(echoMarker, ghostPosition.x - camera.x, ghostPosition.y - camera.y,
                     playerSize, playerSize)
  sheet.drawSprite(3, x - camera.x, y - camera.y, playerSize, playerSize)
  world.drawTileLayer(1, sheet, camera)
  if display.minimap:
    drawOverview(camera, ghostVisible, ghostPosition)
  let footer = mink.toFloat(mink.height() - 44)
  mink.fillRect(0.0, footer, mink.toFloat(mink.width()), 44.0, 26, 33, 44, 225)
  let progress = if visited == checkpoints.zoneCount(): "Complete"
                 else: $visited & "/" & $checkpoints.zoneCount()
  let status = courseName[ord(course)] & " " & progress
  let record = if best > 0: "   Best " & formatRunTime(best) else: ""
  mink.drawText(status & "   " & formatRunTime(timer.runMillis()) & record,
                12.0, footer + 4.0, 1, 224, 242, 228, 255)

  if hasSplitDelta:
    let label = if splitDelta < 0: "Ahead " & formatRunTime(-splitDelta)
                elif splitDelta > 0: "Behind " & formatRunTime(splitDelta)
                else: "On record pace"
    mink.drawText(label, 12.0, footer + 21.0, 1, 178, 228, 214, 255)

  if paused:
    mink.fillRect(0.0, 0.0, mink.toFloat(mink.width()), mink.toFloat(mink.height()), 12, 20, 33, 205)
    mink.fillRect(72.0, 14.0, 216.0, 208.0, 35, 48, 69, 255)
    mink.drawTexture(pauseEmblem, 88.0, 26.0, 40.0, 40.0)
    let heading = if inDisplayMenu: "Display settings" else: "Paused"
    mink.drawText(heading, 139.0, 29.0, 1, 228, 250, 237, 255)
    mink.drawText(courseName[ord(course)], 142.0, 53.0, 1, 185, 224, 214, 255)
    if inDisplayMenu:
      displayMenu.drawMenu()
    else:
      pauseMenu.drawMenu()

proc shutdown*() =
  mink.freeTexture(pauseEmblem)
  mink.freeTexture(echoMarker)
  mink.freeTexture(marker)
  mink.freeTexture(atlas)
