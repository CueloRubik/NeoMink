import mink

var count = 0

proc load*() =
  for ch in mink.loadState():
    if ch >= '0' and ch <= '9' and count < 1000:
      count = count * 10 + ord(ch) - ord('0')

proc update*(dt: float) =
  if mink.mousePressed("left") and count < 1000:
    inc count
    mink.saveState($count)
  if mink.keyDown("escape"):
    mink.quit()

proc draw*() =
  mink.clear(245, 247, 252, 255)
  mink.drawText("Persistent counter", 32.0, 40.0, 3, 31, 39, 58, 255)
  mink.drawText($count, 32.0, 110.0, 4, 77, 65, 161, 255)
  mink.drawText("Click to add one. Press Esc to close.", 32.0, 215.0, 1, 82, 94, 117, 255)
