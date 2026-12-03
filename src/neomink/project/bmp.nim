type
  ImageError* = object of CatchableError
  Bitmap* = object
    width*, height*: int
    pixels*: string
    hasAlpha*: bool

proc invalid(): ref ImageError =
  newException(ImageError, "Invalid BMP. Expected 24- or 32-bit BI_RGB, up to 4096 × 4096")

proc le(data: string; offset, size: int): int =
  for index in 0..<size:
    result = result or (ord(data[offset + index]) shl (8 * index))

proc decodeBmp*(data: string): Bitmap =
  if data.len < 54 or data[0] != 'B' or data[1] != 'M' or
      data.le(2, 4) != data.len or data.le(14, 4) != 40 or
      data.le(26, 2) != 1 or data.le(30, 4) != 0:
    raise invalid()
  result.width = data.le(18, 4)
  let signedHeight = int(cast[int32](uint32(data.le(22, 4))))
  result.height = abs(signedHeight)
  let depth = data.le(28, 2)
  let offset = data.le(10, 4)
  if result.width notin 1..4096 or result.height notin 1..4096 or
      depth notin [24, 32] or offset notin 54..data.len:
    raise invalid()
  let bytes = depth div 8
  let stride = (result.width * bytes + 3) and not 3
  if stride * result.height > data.len - offset:
    raise invalid()
  result.pixels = newString(result.width * result.height * 3)
  for y in 0..<result.height:
    let row = if signedHeight < 0: y else: result.height - y - 1
    for x in 0..<result.width:
      let source = offset + row * stride + x * bytes
      let target = (y * result.width + x) * 3
      result.pixels[target] = data[source + 2]
      result.pixels[target + 1] = data[source + 1]
      result.pixels[target + 2] = data[source]
