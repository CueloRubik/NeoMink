import mink

var
  landscape: mink.Texture
  cropX = 120

proc load*() =
  landscape = mink.loadTexture("ridge.jpg")

proc keyPressed*(key: string) =
  case key
  of "left": cropX = max(0, cropX - 16)
  of "right": cropX = min(mink.textureWidth(landscape) - 88, cropX + 16)
  of "escape": mink.quit()
  else: discard

proc keyRepeated*(key: string) =
  if key in ["left", "right"]: keyPressed(key)

proc draw*() =
  mink.clear(248, 239, 222, 255)
  mink.drawText("Photo Study", 32, 24, 3, 66, 49, 67, 255)
  mink.drawTexture(landscape, 32, 88, 384, 211.2)
  mink.drawTextureRegion(landscape, cropX, 32, 88, 88, 452, 88, 176, 176)
  mink.drawText("Left / Right to move crop", 452, 278, 1, 66, 49, 67, 255)
