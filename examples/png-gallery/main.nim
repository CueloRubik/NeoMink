import mink

var mark: Texture

proc load*() =
  mark = mink.loadTexture("neomink.png")

proc keyPressed*(key: string) =
  if key == "escape": mink.quit()

proc draw*() =
  mink.clear(239, 234, 220, 255)
  mink.fillRect(270, 0, 270, 290, 39, 47, 53, 255)
  mink.drawTexture(mark, 63, 54, 144, 144)
  mink.drawTexture(mark, 333, 54, 144, 144)
  mink.drawText("Light background", 64, 224, 1, 39, 47, 53, 255)
  mink.drawText("Dark background", 336, 224, 1, 239, 234, 220, 255)
