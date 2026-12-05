import mink, mink_ui

const
  paper: Color = (239, 236, 220)
  ink: Color = (41, 56, 56)
  accent: array[4, Color] = [(55, 120, 93), (52, 100, 148), (159, 75, 68), (141, 99, 44)]
  backdrop: Color = (224, 223, 206)

var presses, releases: array[4, int]

proc keyPressed*(key: string) =
  if key == "escape": mink.quit()

proc update*(dt: float) =
  for i in 0..3:
    if mink.gamepadPressed("south", i + 1): inc presses[i]
    if mink.gamepadReleased("south", i + 1): inc releases[i]

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label("Pad Lab", 32, 26, 3, ink)
  label("Move the left stick or press the bottom face button.", 32, 76, 1, ink)
  for i in 0..3:
    let slot = i + 1
    let left = 32 + i * 168
    let x = left + 72
    let y = 205
    label("Pad " & $slot, left, 118, 1, accent[i])
    area((left, 143, 145, 125), backdrop)
    area((x - 1, y - 45, 2, 90), paper)
    area((x - 45, y - 1, 90, 2), paper)
    if not mink.gamepadConnected(slot):
      label("Disconnected", left + 14, y - 10, 1, ink)
      continue
    let dx = mink.toInt(44.0 * mink.gamepadAxis("leftx", slot))
    let dy = mink.toInt(44.0 * mink.gamepadAxis("lefty", slot))
    area((x + dx - 5, y + dy - 5, 11, 11), accent[i])
    let triggerWidth = mink.toInt(145.0 * mink.gamepadAxis("righttrigger", slot))
    area((left, 280, 145, 5), backdrop)
    area((left, 280, triggerWidth, 5), accent[i])
    label(if mink.gamepadDown("south", slot): "South held" else: "South idle", left, 298, 1, ink)
    label("Press " & $presses[i] & "   Release " & $releases[i], left, 324, 1, ink)
