import std/math
import mink, mink_sprites, mink_tiles, mink_zones, mink_input, mink_timing, mink_replay
import mink_minimap
import routes

const
  tileSize = 40
  playerSize = 24.0
  startX = 48.0
  startY = 48.0
  courseName = ["Garden", "Canal"]
  coursePath = ["checkpoints.csv", "canal.csv"]

var
  atlas, marker, echoMarker: mink.Texture
  sheet: SpriteSheet
  garden: TileMap
  world: TileWorld
  overview: Minimap
  showMinimap = true
  course: Course
  courseZones: array[Course, ZoneMap]
  checkpoints: ZoneMap
  tracker: ZoneTracker
  controls: ActionMap
  visited = 0
  timer: RunTimer
  attemptStarted = false
  best = 0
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
  attemptStarted = false

proc selectCourse(selected: Course) =
  course = selected
  checkpoints = courseZones[course]
  tracker = initZoneTracker(checkpoints)
  let saved = readCourseRecords(mink.loadState())[course]
  best = saved.time
  ghost = saved.track
  resetRoute()

proc load*() =
  atlas = mink.loadSvgTexture("garden.svg", 160, 32)
  sheet = initSpriteSheet(atlas, 32, 32)
  garden = loadTileMap("garden.csv", sheet, tileSize, [1, 2])
  let canopy = loadTileMap("canopy.csv", sheet, tileSize)
  world = initTileWorld([garden, canopy])
  overview = initMinimap(world)
  marker = mink.loadSvgTexture("checkpoint.svg", 32, 32)
  echoMarker = mink.loadSvgTexture("ghost.svg", 32, 32)
  for option in Course:
    courseZones[option] = loadZones(coursePath[ord(option)])
    doAssert courseZones[option].zoneCount() > 0, "A course needs checkpoints"
  selectCourse(gardenCourse)
  controls = loadActions("controls.csv")
  for action in ["left", "right", "up", "down", "reset", "quit", "course", "minimap"]:
    doAssert controls.hasAction(action), "Missing action: " & action

proc update*(dt: float) =
  controls.updateActions()
  if controls.actionDown("quit"):
    mink.quit()
    return
  if controls.actionPressed("course"):
    selectCourse(if course == gardenCourse: canalCourse else: gardenCourse)
    return
  if controls.actionPressed("reset"):
    resetRoute()
  if controls.actionPressed("minimap"):
    showMinimap = not showMinimap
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
      inc visited
      if visited == checkpoints.zoneCount():
        timer.stopRun()
        let elapsed = timer.runMillis()
        if elapsed > 0:
          var records = readCourseRecords(mink.loadState())
          let saved = records[course]
          if saved.time > 0 and (best == 0 or saved.time < best):
            best = saved.time
            ghost = saved.track
          if best == 0 or elapsed < best:
            recording.recordReplayPoint(elapsed, x, y, final = true)
            records[course] = ReplayRecord(time: elapsed, track: recording)
            mink.saveState(formatCourseRecords(records))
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
  let ghostVisible = attemptStarted and visited < checkpoints.zoneCount() and ghost.replayPointCount() > 0
  var ghostPosition: ReplayPosition
  if ghostVisible:
    ghostPosition = ghost.positionAt(timer.runMillis())
    mink.drawTexture(echoMarker, ghostPosition.x - camera.x, ghostPosition.y - camera.y,
                     playerSize, playerSize)
  sheet.drawSprite(3, x - camera.x, y - camera.y, playerSize, playerSize)
  world.drawTileLayer(1, sheet, camera)
  if showMinimap:
    drawOverview(camera, ghostVisible, ghostPosition)
  let footer = mink.toFloat(mink.height() - 28)
  mink.fillRect(0.0, footer, mink.toFloat(mink.width()), 28.0, 26, 33, 44, 225)
  let progress = if visited == checkpoints.zoneCount(): "Complete"
                 else: $visited & "/" & $checkpoints.zoneCount()
  let status = courseName[ord(course)] & " " & progress
  let record = if best > 0: "   Best " & formatRunTime(best) else: ""
  mink.drawText(status & "   " & formatRunTime(timer.runMillis()) & record,
                12.0, footer + 4.0, 1, 224, 242, 228, 255)

proc shutdown*() =
  mink.freeTexture(echoMarker)
  mink.freeTexture(marker)
  mink.freeTexture(atlas)
