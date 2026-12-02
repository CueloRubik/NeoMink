import std/os

const bridgeDir = currentSourcePath().parentDir
{.compile: "sdl_bridge.c".}
{.passC: "-I" & bridgeDir.quoteShell.}

type
  DisplayError* = object of CatchableError
  Display* {.importc: "MinkDisplay", header: "sdl_bridge.h", incompleteStruct.} = object
  Rgba* = array[4, cint]
  EventKind* = enum
    none, ignored, closing, focused, blurred, pressed, released
  InputEvent* = tuple[kind: EventKind, key: string]

{.push cdecl, header: "sdl_bridge.h".}
proc openNative(title: cstring; width, height: cint): ptr Display {.importc: "mink_open".}
proc close*(display: ptr Display) {.importc: "mink_close".}
proc errorText(): cstring {.importc: "mink_error".}
proc showNativeNotice(message: cstring; error: bool): bool {.importc: "mink_notice".}
proc confirmNative(message: cstring): cint {.importc: "mink_confirm".}
proc homeNative(path: ptr cstring): cint {.importc: "mink_home".}
proc freeNativePath(path: cstring) {.importc: "mink_free_path".}
proc nextNative(display: ptr Display; key: ptr cstring): cint {.importc: "mink_next_event".}
proc hasFocus*(display: ptr Display): bool {.importc: "mink_focused".}
proc setColor(display: ptr Display; r, g, b, a: cint): bool {.importc: "mink_color".}
proc clearNative(display: ptr Display): bool {.importc: "mink_clear".}
proc fillNative(display: ptr Display; x, y, w, h: cfloat): bool {.importc: "mink_fill".}
proc presentNative(display: ptr Display): bool {.importc: "mink_present".}
{.pop.}

proc require(ok: bool) =
  if not ok:
    raise newException(DisplayError, $errorText())

proc openDisplay*(title: string; width, height: int): ptr Display =
  result = openNative(title.cstring, width.cint, height.cint)
  require(result != nil)

proc showNotice*(message: string; error = false) =
  require showNativeNotice(message.cstring, error)

proc confirmRun*(message: string): bool =
  let choice = confirmNative(message.cstring)
  require(choice >= 0)
  choice == 1

proc chooseProject*(): string =
  var path: cstring
  let status = homeNative(addr path)
  require(status >= 0)
  if status == 1:
    defer: freeNativePath(path)
    result = $path

proc nextEvent*(display: ptr Display): InputEvent =
  var key: cstring
  result.kind = EventKind(nextNative(display, addr key))
  if key != nil:
    result.key = $key

proc clear*(display: ptr Display; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require clearNative(display)

proc fill*(display: ptr Display; rect: array[4, cfloat]; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require fillNative(display, rect[0], rect[1], rect[2], rect[3])

proc present*(display: ptr Display) =
  require presentNative(display)
