import std/[os, unicode]

{.compile: "state_linux.c".}

type StateError* = object of CatchableError

const stateLimit = 64 * 1024

proc readNative(base, id: cstring; bytes: pointer; capacity: cint): cint
    {.importc: "neoferret_read_state", cdecl.}
proc writeNative(base, id: cstring; bytes: pointer; length: cint): cint
    {.importc: "neoferret_write_state", cdecl.}

proc dataRoot(): string =
  result = getEnv("XDG_DATA_HOME")
  if not result.isAbsolute():
    result = getHomeDir() / ".local" / "share"
  try:
    createDir(result)
  except OSError as err:
    raise newException(StateError, "No se pudo preparar el directorio de datos", err)

proc validate(text: string) =
  if text.len > stateLimit or '\0' in text or validateUtf8(text) != -1:
    raise newException(StateError, "El estado debe ser UTF-8 sin NUL y de hasta 64 KiB")

proc loadState*(id: string): string =
  let base = dataRoot()
  result = newString(stateLimit + 1)
  let count = readNative(base.cstring, id.cstring, addr result[0], cint(result.len))
  if count < 0:
    raise newException(StateError, "No se pudo leer el estado de la aplicación")
  result.setLen(count)
  validate(result)

proc saveState*(id, text: string) =
  validate(text)
  let base = dataRoot()
  let bytes = if text.len == 0: nil else: unsafeAddr text[0]
  if writeNative(base.cstring, id.cstring, bytes, cint(text.len)) != 0:
    raise newException(StateError, "No se pudo guardar el estado de la aplicación")
