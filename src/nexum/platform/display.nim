import std/os

const bridgeDir = currentSourcePath().parentDir
{.compile: "sdl_bridge.c".}
{.passC: "-I" & bridgeDir.quoteShell.}

type
  DisplayError* = object of CatchableError
  Display* {.importc: "NxDisplay", header: "sdl_bridge.h", incompleteStruct.} = object
  Rgba* = array[4, cint]

{.push cdecl, header: "sdl_bridge.h".}
proc openNative(title: cstring; width, height: cint): ptr Display {.importc: "nx_open".}
proc close*(display: ptr Display) {.importc: "nx_close".}
proc errorText(): cstring {.importc: "nx_error".}
proc pollClose*(display: ptr Display): bool {.importc: "nx_poll_close".}
proc keyDownNative(display: ptr Display; key: cstring): bool {.importc: "nx_key_down".}
proc setColor(display: ptr Display; r, g, b, a: cint): bool {.importc: "nx_color".}
proc clearNative(display: ptr Display): bool {.importc: "nx_clear".}
proc fillNative(display: ptr Display; x, y, w, h: cfloat): bool {.importc: "nx_fill".}
proc presentNative(display: ptr Display): bool {.importc: "nx_present".}
{.pop.}

proc require(ok: bool) =
  if not ok:
    raise newException(DisplayError, $errorText())

proc openDisplay*(title: string; width, height: int): ptr Display =
  result = openNative(title.cstring, width.cint, height.cint)
  require(result != nil)

proc keyDown*(display: ptr Display; key: string): bool =
  keyDownNative(display, key.cstring)

proc clear*(display: ptr Display; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require clearNative(display)

proc fill*(display: ptr Display; rect: array[4, cfloat]; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require fillNative(display, rect[0], rect[1], rect[2], rect[3])

proc present*(display: ptr Display) =
  require presentNative(display)
