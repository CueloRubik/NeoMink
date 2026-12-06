import mink

type
  SpriteSheet* = object
    texture: mink.Texture
    columns, rows, cellWidth, cellHeight: int
  SpriteAnimation* = object
    first, count, offset: int
    secondsPerFrame, elapsed: float
    looping, done: bool

proc initSpriteSheet*(texture: mink.Texture; cellWidth, cellHeight: int): SpriteSheet =
  doAssert cellWidth > 0 and cellHeight > 0, "Sprite cells must have positive dimensions"
  let width = mink.textureWidth(texture)
  let height = mink.textureHeight(texture)
  doAssert width >= cellWidth and height >= cellHeight and
    width mod cellWidth == 0 and height mod cellHeight == 0,
    "Texture dimensions must be exact multiples of the sprite cell size"
  SpriteSheet(texture: texture, columns: width div cellWidth, rows: height div cellHeight,
              cellWidth: cellWidth, cellHeight: cellHeight)

proc frameCount*(sheet: SpriteSheet): int =
  sheet.columns * sheet.rows

proc drawSprite*(sheet: SpriteSheet; frame: int; x, y, w, h: float) =
  doAssert frame >= 0 and frame < sheet.frameCount(), "Sprite frame out of range"
  let sx = (frame mod sheet.columns) * sheet.cellWidth
  let sy = (frame div sheet.columns) * sheet.cellHeight
  mink.drawTextureRegion(sheet.texture, sx, sy, sheet.cellWidth, sheet.cellHeight, x, y, w, h)

proc initSpriteAnimation*(sheet: SpriteSheet; first, count: int; fps: float;
                          looping = true): SpriteAnimation =
  let total = sheet.frameCount()
  doAssert first >= 0 and first < total and count > 0 and count <= total - first,
    "Animation frames must fit inside the sprite sheet"
  doAssert fps >= 0.125 and fps <= 120.0, "Animation fps must be between 0.125 and 120"
  SpriteAnimation(first: first, count: count, secondsPerFrame: 1.0 / fps, looping: looping)

proc currentFrame*(animation: SpriteAnimation): int =
  animation.first + animation.offset

proc finished*(animation: SpriteAnimation): bool =
  animation.done

proc restart*(animation: var SpriteAnimation) =
  animation.offset = 0
  animation.elapsed = 0.0
  animation.done = false

proc advance*(animation: var SpriteAnimation; dt: float) =
  doAssert animation.count > 0, "Initialize the sprite animation before advancing it"
  doAssert dt >= 0.0 and dt <= 60.0, "Animation delta must be between zero and 60 seconds"
  if animation.done:
    return
  animation.elapsed += dt
  let steps = mink.toInt(animation.elapsed / animation.secondsPerFrame)
  if steps == 0:
    return
  animation.elapsed = max(0.0, animation.elapsed - mink.toFloat(steps) * animation.secondsPerFrame)
  if animation.looping:
    animation.offset = (animation.offset + steps) mod animation.count
  elif steps >= animation.count - animation.offset:
    animation.offset = animation.count - 1
    animation.elapsed = 0.0
    animation.done = true
  else:
    animation.offset += steps
