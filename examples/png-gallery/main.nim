import neomink

var mark: Texture

proc load*() =
  mark = neomink.loadTexture("neomink.png")

proc keyPressed*(key: string) =
  if key == "escape": neomink.quit()

proc draw*() =
  neomink.clear(239, 234, 220, 255)
  neomink.fillRect(270, 0, 270, 290, 39, 47, 53, 255)
  neomink.drawTexture(mark, 63, 54, 144, 144)
  neomink.drawTexture(mark, 333, 54, 144, 144)
  neomink.drawText("Light background", 64, 224, 1, 39, 47, 53, 255)
  neomink.drawText("Dark background", 336, 224, 1, 239, 234, 220, 255)
