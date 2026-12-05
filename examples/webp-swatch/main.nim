import mink

var swatch: mink.Texture

proc load*() =
  swatch = mink.loadTexture("mint.webp")

proc keyPressed*(key: string) =
  if key == "escape": mink.quit()

proc draw*() =
  mink.clear(240, 235, 216, 255)
  mink.fillRect(255, 0, 255, 270, 30, 55, 53, 255)
  mink.drawTexture(swatch, 68, 50, 120, 120)
  mink.drawTexture(swatch, 322, 50, 120, 120)
  mink.drawText("WebP over ivory", 68, 202, 1, 30, 55, 53, 255)
  mink.drawText("WebP over petrol", 322, 202, 1, 240, 235, 216, 255)
