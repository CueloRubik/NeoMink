import std/[os, strutils]

{.compile: "gamepads_linux.c".}
const bridgeDir = currentSourcePath().parentDir
{.passC: "-I" & bridgeDir.quoteShell.}

type
  Gamepads* {.importc: "NeoMinkGamepads", header: "gamepads_linux.h", incompleteStruct.} = object
  PadButtonMode* = enum padHeld, padPressed, padReleased

const
  gamepadSlots* = 4
  buttonNames = ["south", "east", "west", "north", "back", "guide", "start", "leftstick",
                 "rightstick", "leftshoulder", "rightshoulder", "dpadup", "dpaddown",
                 "dpadleft", "dpadright"]
  axisNames = ["leftx", "lefty", "rightx", "righty", "lefttrigger", "righttrigger"]

{.push header: "gamepads_linux.h", cdecl.}
proc openGamepads*(): ptr Gamepads {.importc: "neomink_gamepads_open".}
proc closeGamepads*(pads: ptr Gamepads) {.importc: "neomink_gamepads_close".}
proc sampleGamepads*(pads: ptr Gamepads; focused: bool) {.importc: "neomink_gamepads_sample".}
proc connectedNative(pads: ptr Gamepads; slot: cint): bool {.importc: "neomink_pad_connected".}
proc buttonNative(pads: ptr Gamepads; slot, button, mode: cint): bool {.importc: "neomink_pad_button".}
proc axisNative(pads: ptr Gamepads; slot, axis: cint): cfloat {.importc: "neomink_pad_axis".}
{.pop.}

proc connected*(pads: ptr Gamepads; slot: int): bool =
  connectedNative(pads, cint(slot - 1))

proc buttonState*(pads: ptr Gamepads; slot: int; button: string; mode: PadButtonMode): bool =
  let index = buttonNames.find(button.toLowerAscii())
  if index < 0: raise newException(ValueError, "Unknown gamepad button")
  buttonNative(pads, cint(slot - 1), cint(index), cint(ord(mode)))

proc axisValue*(pads: ptr Gamepads; slot: int; axis: string): float =
  let index = axisNames.find(axis.toLowerAscii())
  if index < 0: raise newException(ValueError, "Unknown gamepad axis")
  float(axisNative(pads, cint(slot - 1), cint(index)))
