import std/strutils
import ./bmp
export bmp

{.compile: "png_linux.c".}
{.passL: "-Wl,-l:libpng16.so.16".}

const pngSignature = "\x89PNG\r\n\x1a\n"

proc decodePngNative(data: pointer; size: csize_t; width, height: cint; rgba: pointer): bool
    {.importc: "neomink_decode_png", cdecl.}

proc pngDimension(data: string; offset: int): int =
  for index in offset..<offset + 4:
    result = (result shl 8) or ord(data[index])

proc invalidPng(): ref ImageError =
  newException(ImageError, "Invalid PNG. Expected a PNG up to 4096 × 4096")

proc decodeImage*(data: string): Bitmap =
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
