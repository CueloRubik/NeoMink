import std/[os, posix, strutils, unicode]

{.compile: "assets_linux.c".}

type AssetError* = object of CatchableError

const
  resourceLimit = 1_048_576
  initial = {'A'..'Z', 'a'..'z', '0'..'9', '_'}
  allowed = initial + {'.', '-'}

proc openAsset(root, path: cstring): cint {.importc: "neomink_open_asset", cdecl.}

proc readAsset*(root, path: string; limit: int; text = false): string =
  if path.len notin 1..240:
    raise newException(AssetError, "Invalid asset path")
  let parts = path.split('/')
  if parts.len > 32:
    raise newException(AssetError, "Invalid asset path")
  for part in parts:
    if part.len notin 1..63 or part[0] notin initial or
        part.find({'\0'..'\255'} - allowed) >= 0:
      raise newException(AssetError, "Invalid asset path")

  let descriptor = openAsset(root.cstring, path.cstring)
  if descriptor < 0:
    raise newException(AssetError, if text: "Could not open the text asset" else: "Could not open the asset")
  defer: discard posix.close(descriptor)
  var buffer: array[8192, char]
  while true:
    let count = posix.read(descriptor, addr buffer[0], buffer.len)
    if count == 0:
      break
    if count < 0:
      if osLastError() == OSErrorCode(EINTR):
        continue
      raise newException(AssetError, if text: "Could not read the text asset" else: "Could not read the asset")
    if result.len + count > limit:
      raise newException(AssetError, "Asset exceeds the byte limit")
    let offset = result.len
    result.setLen(offset + count)
    copyMem(addr result[offset], addr buffer[0], count)

proc readBinaryAsset*(root, path: string): string =
  readAsset(root, path, resourceLimit)

proc readTextAsset*(root, path: string; limit = resourceLimit): string =
  result = readAsset(root, path, limit, text = true)
  if result.startsWith("\xEF\xBB\xBF") or '\0' in result or validateUtf8(result) != -1:
    raise newException(AssetError, "Asset must be UTF-8 without a BOM or NUL")
