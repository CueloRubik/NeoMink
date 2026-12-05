import std/strutils
import ./bmp
export bmp

{.compile: "png_linux.c".}
{.compile: "svg_linux.c".}
{.compile: "jpeg_linux.c".}
{.compile: "webp_linux.c".}
{.passL: "-lwebp".}
{.passL: "-lturbojpeg".}
{.passL: "-Wl,-l:libpng16.so.16".}

const pngSignature = "\x89PNG\r\n\x1a\n"

proc decodePngNative(data: pointer; size: csize_t; width, height: cint; rgba: pointer): bool
    {.importc: "neomink_decode_png", cdecl.}

proc decodeJpegNative(data: pointer; size: csize_t; width, height: ptr cint): pointer
    {.importc: "neomink_decode_jpeg", cdecl.}
proc releaseJpegNative(pixels: pointer) {.importc: "neomink_release_jpeg", cdecl.}

proc decodeJpeg(data: string): Bitmap =
  var width, height: cint
  let pixels = decodeJpegNative(unsafeAddr data[0], csize_t(data.len), addr width, addr height)
  if pixels == nil:
    raise newException(ImageError, "Invalid or unsupported JPEG. Expected RGB or grayscale up to 4096 × 4096")
  defer: releaseJpegNative(pixels)
  result.width = int(width)
  result.height = int(height)
  result.pixels = newString(result.width * result.height * 3)
  copyMem(addr result.pixels[0], pixels, result.pixels.len)

proc decodeWebpNative(data: pointer; size: csize_t; width, height: ptr cint): pointer
    {.importc: "neomink_decode_webp", cdecl.}
proc releaseWebpNative(pixels: pointer) {.importc: "neomink_release_webp", cdecl.}

proc decodeWebp(data: string): Bitmap =
  var width, height: cint
  let pixels = decodeWebpNative(unsafeAddr data[0], csize_t(data.len), addr width, addr height)
  if pixels == nil:
    raise newException(ImageError, "Invalid or unsupported WebP. Expected a still image up to 4096 × 4096")
  defer: releaseWebpNative(pixels)
  result.width = int(width)
  result.height = int(height)
  result.hasAlpha = true
  result.pixels = newString(result.width * result.height * 4)
  copyMem(addr result.pixels[0], pixels, result.pixels.len)

proc pngDimension(data: string; offset: int): int =
  for index in offset..<offset + 4:
    result = (result shl 8) or ord(data[index])

proc invalidPng(): ref ImageError =
  newException(ImageError, "Invalid PNG. Expected a PNG up to 4096 × 4096")

proc decodeImage*(data: string): Bitmap =
  if data.len >= 12 and data.startsWith("RIFF") and data[8..<12] == "WEBP":
    return decodeWebp(data)
  if data.startsWith("\xFF\xD8"):
    return decodeJpeg(data)
  if not data.startsWith(pngSignature):
    return decodeBmp(data)

  if data.len < 33 or data[12..<16] != "IHDR":
    raise invalidPng()
  result.width = pngDimension(data, 16)
  result.height = pngDimension(data, 20)
  if result.width notin 1..4096 or result.height notin 1..4096:
    raise invalidPng()
  result.pixels = newString(result.width * result.height * 4)
  result.hasAlpha = true
  if not decodePngNative(unsafeAddr data[0], csize_t(data.len), cint(result.width),
                        cint(result.height), addr result.pixels[0]):
    raise invalidPng()

proc renderSvgNative(data: pointer; size: csize_t; width, height: cint; rgba: pointer): bool
    {.importc: "neomink_render_svg", cdecl.}

proc rasterizeSvg*(data: string; width, height: int): Bitmap =
  if data.len == 0 or width notin 1..4096 or height notin 1..4096:
    raise newException(ImageError, "Invalid SVG or texture dimensions")
  result = Bitmap(width: width, height: height, hasAlpha: true,
                  pixels: newString(width * height * 4))
  if not renderSvgNative(unsafeAddr data[0], csize_t(data.len), cint(width), cint(height),
                        addr result.pixels[0]):
    raise newException(ImageError, "Invalid or unsupported SVG")
