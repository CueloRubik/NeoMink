import std/[algorithm, monotimes, os, times]
import ../platform/display
import ../project/config
import ./[script, session]

const framePeriod = initDuration(nanoseconds = 1_000_000_000 div 60)

proc dispatchEvents(game: Session; script: Script; active: var bool): bool =
  game.phase = handlingInput
  game.display.beginInput()
  for index in 0..<256:
    let event = game.display.nextEvent()
    case event.kind
    of none: break
    of ignored, droppedFile: discard
    of closing: return false
    of focused: active = true
    of blurred:
      active = false
      game.held.sort(order = SortOrder.Descending)
      while game.held.len > 0 and not game.quitRequested:
        script.invoke(keyReleased, value = game.held.pop())
    of pressed:
      if active and event.value notin game.held:
        game.held.add(event.value)
        script.invoke(keyPressed, value = event.value)
    of released:
      let index = game.held.find(event.value)
      if index >= 0:
        game.held.delete(index)
        script.invoke(keyReleased, value = event.value)
    of repeated:
      if active and event.value in game.held:
        script.invoke(keyRepeated, value = event.value)
    of enteredText:
      if active: script.invoke(textEntered, value = event.value)
    of editingText:
      if active: script.invoke(textEditing, value = event.value)
    if game.quitRequested:
      return false
  not game.quitRequested

proc runProject*(project: Project; applicationId = ""; icon = "") =
  let game = newSession(project)
  let script = openScript(project, game)
  game.phase = configuring
  script.invoke(configure)
  let settings = game.finishConfiguration()
  if applicationId.len != 0:
    if settings.applicationId != applicationId or settings.stateId notin ["", applicationId]:
      raise newException(GameError, "configure() changed the built application ID.")
    putEnv("SDL_APP_ID", "neomink-" & applicationId)
  game.display = openDisplay(settings.title, settings.width, settings.height, settings.resizable)
  defer: game.display.close()
  game.display.setSmoothing(not settings.pixelGraphics)
  if icon.len != 0: game.display.setWindowIcon(icon.cstring)
  defer: game.clearTextures()
  defer: game.clearFonts()
  defer: game.clearAudio()
  game.startGamepads()
  defer: game.clearGamepads()
  var active = game.display.hasFocus()

  game.phase = loading
  script.invoke(load)
  var previous: MonoTime
  var firstFrame = true
  while not game.quitRequested and dispatchEvents(game, script, active):
    let start = getMonoTime()
    let dt = if firstFrame: 0.0
             else: min(0.25, float((start - previous).inNanoseconds) / 1_000_000_000.0)
    previous = start
    firstFrame = false
    game.collectAudio()
    game.pollGamepads(active)
    game.phase = updating
    script.invoke(update, dt)
    if game.quitRequested:
      break
    game.display.beginFrame()
    game.display.clear([0.cint, 0.cint, 0.cint, 255.cint])
    game.display.resetClip()
    game.phase = drawing
    script.invoke(draw)
    if game.quitRequested:
      game.display.resolveFrame()
      break
    game.display.present()
    let remaining = (start + framePeriod - getMonoTime()).inNanoseconds
    if remaining > 0:
      sleep(int((remaining + 999_999) div 1_000_000))

  game.phase = shuttingDown
  script.invoke(shutdown)
