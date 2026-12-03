import neomink

const
  rounds = 12
  goalSeconds = 24.0
  order = [4, 0, 8, 2, 6, 1, 7, 3, 5, 0, 6, 4]
  originX = 120.0
  originY = 97.0
  pitch = 128.0
  side = 112.0

type Color = tuple[r, g, b: int]
var
  score = 0
  timer = goalSeconds
  feedback = 0.0
  hasWon, finished = false
  crosshair = true

proc reset() =
  score = 0
  timer = goalSeconds
  feedback = 0.0
  finished = false
  hasWon = false

proc load*() =
  neomink.log("Crystal Beacon is ready. Click the gold beacons. Right-click or press R to restart.")

proc keyPressed*(key: string) =
  case key
  of "escape": neomink.quit()
  of "r": reset()
  else: discard

proc hovered(): int =
  if not neomink.mouseInside():
    return -1
  let x = neomink.mouseX() - originX
  let y = neomink.mouseY() - originY
  if x < 0.0 or y < 0.0 or x >= pitch * 3.0 or y >= pitch * 3.0:
    return -1
  let col = neomink.toInt(x / pitch)
  let row = neomink.toInt(y / pitch)
  if x - neomink.toFloat(col) * pitch >= side or y - neomink.toFloat(row) * pitch >= side:
    return -1
  return row * 3 + col

proc update*(dt: float) =
  if neomink.mousePressed("right"):
    reset()
  if neomink.mousePressed("middle"):
    crosshair = not crosshair
  if neomink.mouseReleased("left"):
    feedback = 0.13
  feedback = max(0.0, feedback - dt)
  if finished:
    return

  timer = max(0.0, timer - dt)
  if neomink.mousePressed("left") and neomink.mouseInside():
    if hovered() == order[score]:
      inc score
      if score == rounds:
        hasWon = true
        finished = true
        neomink.log("All twelve beacons are lit.")
    else:
      timer = max(0.0, timer - 1.5)

  if timer <= 0.0 and not finished:
    finished = true
    neomink.log("Time is up. Press R to retry.")

proc rect(x, y, w, h: float; c: Color) =
  neomink.fillRect(x, y, w, h, c.r, c.g, c.b, 255)

proc draw*() =
  neomink.clear(19, 22, 41, 255)
  rect(120.0, 38.0, 368.0, 12.0, (49, 52, 78))
  rect(120.0, 38.0, 368.0 * timer / goalSeconds, 12.0, (117, 214, 195))
  for index in 0..<rounds:
    let tone = if index < score: (175, 238, 200) else: (58, 60, 98)
    rect(120.0 + 31.0 * neomink.toFloat(index), 62.0, 24.0, 6.0, tone)

  let current = hovered()
  for index in 0..<9:
    let x = originX + pitch * neomink.toFloat(index mod 3)
    let y = originY + pitch * neomink.toFloat(index div 3)
    rect(x, y, side, side, if index == current: (88, 88, 133) else: (49, 52, 83))
    rect(x + 4.0, y + 4.0, side - 8.0, side - 8.0, (31, 36, 63))
    if not finished and index == order[score]:
      rect(x + 35.0, y + 35.0, 42.0, 42.0, (225, 164, 94))
      rect(x + 43.0, y + 43.0, 26.0, 26.0, (255, 223, 145))

  if finished:
    let tone = if hasWon: (102, 219, 173) else: (220, 115, 134)
    rect(220.0, 216.0, 184.0, 92.0, (18, 22, 36))
    rect(262.0, 252.0, 100.0, 12.0, tone)

  if crosshair and neomink.mouseInside():
    let x = neomink.mouseX()
    let y = neomink.mouseY()
    let tone = if neomink.mouseDown("left") or feedback > 0.0: (249, 188, 122) else: (175, 239, 216)
    rect(x - 9.0, y - 1.0, 18.0, 2.0, tone)
    rect(x - 1.0, y - 9.0, 2.0, 18.0, tone)
