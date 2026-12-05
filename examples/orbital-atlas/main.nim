import mink

const cell = 24
var atlas = mink.noTexture
var frame = 0
var elapsed = 0.0

proc load*() =
  atlas = mink.loadTexture("orbit.bmp")
  doAssert mink.textureWidth(atlas) == cell * 4
  doAssert mink.textureHeight(atlas) == cell
  mink.log("Orbital Atlas is ready. Press Esc to close.")

proc keyPressed*(key: string) =
  if key == "escape":
    mink.quit()

proc update*(dt: float) =
  elapsed += dt
  while elapsed >= 0.14:
    elapsed -= 0.14
    frame = (frame + 1) mod 4

proc draw*() =
  mink.clear(16, 21, 36, 255)
  mink.drawTextureRegion(atlas, frame * cell, 0, cell, cell,
                              144.0, 28.0, 192.0, 192.0)
  mink.drawTexture(atlas, 48.0, 232.0, 384.0, 72.0)

proc shutdown*() =
  mink.freeTexture(atlas)
