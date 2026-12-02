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
    of ignored: discard
    of closing: return false
    of focused: active = true
    of blurred:
      active = false
      game.held.sort(order = SortOrder.Descending)
      while game.held.len > 0 and not game.quitRequested:
        script.invoke(keyReleased, key = game.held.pop())
    of pressed:
      if active and event.key notin game.held:
        game.held.add(event.key)
        script.invoke(keyPressed, key = event.key)
    of released:
      let index = game.held.find(event.key)
      if index >= 0:
        game.held.delete(index)
        script.invoke(keyReleased, key = event.key)
    if game.quitRequested:
      return false
  not game.quitRequested

proc runProject*(project: Project) =
  let game = newSession(project)
  let script = openScript(project, game)
  game.display = openDisplay(project.title, project.width, project.height)
  defer: game.display.close()
  defer: game.clearTextures()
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
    game.phase = updating
    script.invoke(update, dt)
    if game.quitRequested:
      break
    game.display.clear([0.cint, 0.cint, 0.cint, 255.cint])
    game.phase = drawing
    script.invoke(draw)
    if game.quitRequested:
      break
    game.display.present()
    let remaining = (start + framePeriod - getMonoTime()).inNanoseconds
    if remaining > 0:
      sleep(int((remaining + 999_999) div 1_000_000))

  game.phase = shuttingDown
  script.invoke(shutdown)
