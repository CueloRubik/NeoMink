import neoferret
import game/[board, render, rules]

var
  maps: array[sectors, string]
  gameState: Game
  moveClock = 0.0

proc load*() =
  const files = ["sector1.txt", "sector2.txt", "sector3.txt"]
  for index in 0..<sectors:
    maps[index] = neoferret.readText(files[index])
    discard decodeBoard(maps[index])
  gameState.reset(maps[0])
  neoferret.log("Circuito Prisma listo. Flechas para moverte. P pausa, R reinicia y Escape cierra.")

proc direction(key: string): Cell =
  case key
  of "left": (-1, 0)
  of "right": (1, 0)
  of "up": (0, -1)
  of "down": (0, 1)
  else: (0, 0)

proc keyPressed*(key: string) =
  case key
  of "escape": neoferret.quit()
  of "p": gameState.togglePause()
  of "r":
    gameState.reset(maps[0])
    moveClock = 0.0
  of "left", "right", "up", "down":
    gameState.move(direction(key), maps)
    moveClock = 0.19
  else: discard

proc update*(dt: float) =
  if gameState.outcome != playing:
    return
  gameState.advance(dt, maps[gameState.sector - 1])
  if moveClock > 0.0:
    moveClock -= dt
    return
  for key in ["left", "right", "up", "down"]:
    if neoferret.keyDown(key):
      gameState.move(direction(key), maps)
      moveClock = 0.14
      break

proc draw*() =
  drawGame(gameState)
