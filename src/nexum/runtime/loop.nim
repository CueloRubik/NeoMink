import std/[monotimes, os, times]
import ../platform/display
import ../project/config
import ./[script, session]

const framePeriod = initDuration(nanoseconds = 1_000_000_000 div 60)

proc runProject*(project: Project) =
  let game = newSession(project)
  let script = openScript(project, game)
  game.display = openDisplay(project.title, project.width, project.height)
  defer: game.display.close()

  game.phase = loading
  script.invoke(load)
  var previous: MonoTime
  var firstFrame = true
  while not game.quitRequested and not game.display.pollClose():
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
