import neomink

const cell = 24
var atlas = neomink.noTexture
var frame = 0
var elapsed = 0.0

proc load*() =
  atlas = neomink.loadTexture("orbit.bmp")
  doAssert neomink.textureWidth(atlas) == cell * 4
  doAssert neomink.textureHeight(atlas) == cell
  neomink.log("Orbital Atlas is ready. Press Esc to close.")

proc keyPressed*(key: string) =
  if key == "escape":
    neomink.quit()

proc update*(dt: float) =
  elapsed += dt
  while elapsed >= 0.14:
    elapsed -= 0.14
    frame = (frame + 1) mod 4

proc draw*() =
  neomink.clear(16, 21, 36, 255)
  neomink.drawTextureRegion(atlas, frame * cell, 0, cell, cell,
                              144.0, 28.0, 192.0, 192.0)
  neomink.drawTexture(atlas, 48.0, 232.0, 384.0, 72.0)

proc shutdown*() =
  neomink.freeTexture(atlas)
