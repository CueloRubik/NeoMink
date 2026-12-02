import std/[os, posix, strutils, unicode]

{.compile: "assets_linux.c".}

type AssetError* = object of CatchableError

const
  resourceLimit = 1_048_576
  initial = {'A'..'Z', 'a'..'z', '0'..'9', '_'}
  allowed = initial + {'.', '-'}

proc openAsset(root, path: cstring): cint {.importc: "neoferret_open_asset", cdecl.}

proc readAsset*(root, path: string; limit: int; text = false): string =
  if path.len notin 1..240:
    raise newException(AssetError, "Ruta de recurso inválida")
  let parts = path.split('/')
  if parts.len > 32:
    raise newException(AssetError, "Ruta de recurso inválida")
  for part in parts:
    if part.len notin 1..63 or part[0] notin initial or
        part.find({'\0'..'\255'} - allowed) >= 0:
      raise newException(AssetError, "Ruta de recurso inválida")

  let descriptor = openAsset(root.cstring, path.cstring)
  if descriptor < 0:
    raise newException(AssetError, if text: "No se pudo abrir el recurso de texto" else: "No se pudo abrir el recurso")
  defer: discard posix.close(descriptor)
  var buffer: array[8192, char]
  while true:
    let count = posix.read(descriptor, addr buffer[0], buffer.len)
    if count == 0:
      break
    if count < 0:
      if osLastError() == OSErrorCode(EINTR):
        continue
      raise newException(AssetError, "No se pudo leer el recurso de texto")
    if result.len + count > limit:
      raise newException(AssetError, "El recurso supera el límite de bytes")
    let offset = result.len
    result.setLen(offset + count)
    copyMem(addr result[offset], addr buffer[0], count)

proc readTextAsset*(root, path: string): string =
  result = readAsset(root, path, resourceLimit, text = true)
  if result.startsWith("\xEF\xBB\xBF") or '\0' in result or validateUtf8(result) != -1:
    raise newException(AssetError, "El recurso debe ser UTF-8 sin BOM ni NUL")
