import mink

var small, large: mink.Texture

proc load*() =
  small = mink.loadSvgTexture("compass.svg", 80, 80)
  large = mink.loadSvgTexture("compass.svg", 200, 200)

proc keyPressed*(key: string) =
  if key == "escape": mink.quit()

proc draw*() =
  mink.clear(245, 238, 224, 255)
  mink.fillRect(310, 0, 310, 330, 42, 32, 60, 255)
  mink.drawText("Vector Plate", 30, 24, 3, 52, 38, 63, 255)
  mink.drawTexture(small, 115, 115, 80, 80)
  mink.drawTexture(large, 365, 74, 200, 200)
  mink.drawText("80 × 80", 120, 282, 1, 52, 38, 63, 255)
  mink.drawText("200 × 200", 428, 282, 1, 235, 218, 252, 255)
