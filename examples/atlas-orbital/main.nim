import neoferret

const cell = 24
var atlas = neoferret.noTexture
var frame = 0
var elapsed = 0.0

proc load*() =
  atlas = neoferret.loadTexture("orbita.bmp")
  doAssert neoferret.textureWidth(atlas) == cell * 4
  doAssert neoferret.textureHeight(atlas) == cell
  neoferret.log("Atlas Orbital listo. Escape cierra la ventana.")

proc keyPressed*(key: string) =
  if key == "escape":
    neoferret.quit()

proc update*(dt: float) =
  elapsed += dt
  while elapsed >= 0.14:
    elapsed -= 0.14
    frame = (frame + 1) mod 4

proc draw*() =
  neoferret.clear(16, 21, 36, 255)
  neoferret.drawTextureRegion(atlas, frame * cell, 0, cell, cell,
                              144.0, 28.0, 192.0, 192.0)
  neoferret.drawTexture(atlas, 48.0, 232.0, 384.0, 72.0)

proc shutdown*() =
  neoferret.freeTexture(atlas)
