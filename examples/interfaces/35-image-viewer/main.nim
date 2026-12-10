import mink

var image = mink.noTexture
var zoom = 4.0

proc load*() =
  image = mink.loadTexture("tiles.bmp")

proc keyPressed*(key: string) =
  if key == "up": zoom = min(8.0, zoom + 1)
  elif key == "down": zoom = max(1.0, zoom - 1)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  let size = 64 * zoom
  mink.setDrawClip(130, 55, 540, 340)
  mink.drawTexture(image, 400 - size / 2, 225 - size / 2, size, size)
  mink.resetDrawClip()
