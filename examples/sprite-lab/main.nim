import mink, mink_sprites

var
  atlas: mink.Texture
  sheet: SpriteSheet
  idle, pulse: SpriteAnimation
  paused = false

proc load*() =
  atlas = mink.loadSvgTexture("beacon.svg", 128, 64)
  sheet = initSpriteSheet(atlas, 32, 32)
  idle = initSpriteAnimation(sheet, 0, 4, 4.0)
  pulse = initSpriteAnimation(sheet, 4, 4, 8.0, looping = false)

proc keyPressed*(key: string) =
  case key
  of "space": pulse.restart()
  of "p": paused = not paused
  of "escape": mink.quit()
  else: discard

proc update*(dt: float) =
  if not paused:
    idle.advance(dt)
    pulse.advance(dt)

proc draw*() =
  mink.clear(37, 24, 56, 255)
  mink.drawText("Beacon Workshop", 30.0, 26.0, 2, 244, 229, 255, 255)
  mink.drawText("Loop", 100.0, 88.0, 1, 231, 201, 252, 255)
  mink.drawText("One shot", 322.0, 88.0, 1, 231, 201, 252, 255)
  sheet.drawSprite(idle.currentFrame(), 74.0, 112.0, 96.0, 96.0)
  sheet.drawSprite(pulse.currentFrame(), 306.0, 112.0, 96.0, 96.0)
  mink.drawText("Space: replay    P: pause    Esc: close", 30.0, 248.0, 1, 231, 201, 252, 255)

proc shutdown*() =
  mink.freeTexture(atlas)
