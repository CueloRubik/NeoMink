import mink

const
  targetX = [104.0, 418.0, 260.0, 478.0, 174.0]
  targetY = [150.0, 236.0, 201.0, 138.0, 269.0]
  targetSize = 48.0

var score = 0

proc keyPressed*(key: string) =
  if key == "escape":
    mink.quit()
  elif key == "r":
    score = 0

proc update*(dt: float) =
  if score < targetX.len and mink.mouseInside() and mink.mousePressed("left"):
    let x = mink.mouseX()
    let y = mink.mouseY()
    if x >= targetX[score] and x < targetX[score] + targetSize and
        y >= targetY[score] and y < targetY[score] + targetSize:
      inc score

proc draw*() =
  mink.clear(27, 22, 43, 255)
  mink.drawText("Target Trail", 28.0, 24.0, 2, 243, 232, 255, 255)
  mink.drawText($score & " / 5", 28.0, 74.0, 1, 217, 191, 252, 255)
  if score < targetX.len:
    mink.fillRect(targetX[score], targetY[score], targetSize, targetSize, 190, 132, 251, 255)
  else:
    mink.drawText("Trail complete", 28.0, 153.0, 2, 187, 238, 216, 255)
  mink.drawText("Click the targets   R to restart   Esc to close", 28.0, 323.0, 1, 217, 191, 252, 255)
