import nx
import game/motion

var x = 40.0

proc load*() =
  nx.log("Usa las flechas para mover el marcador y Escape para salir.")

proc update*(dt: float) =
  if nx.keyDown("Escape"):
    nx.quit()
    return
  var direction = 0.0
  if nx.keyDown("Left"):
    direction -= 1.0
  if nx.keyDown("Right"):
    direction += 1.0
  x = motion.advance(x, direction, dt)

proc draw*() =
  nx.clear(14, 19, 29, 255)
  nx.fillRect(x, 209.0, 32.0, 32.0, 81, 209, 184, 255)
