import std/[json, math]
import compiler/[nimeval, vm, vmdef]
import ../platform/[display, gamepads]
import ../project/json_assets
import ./session

proc registerGuestApi*(interpreter: Interpreter; session: Session) =
  interpreter.implementRoutine("stdlib", "math", "sqrt", proc (args: VmArgs) =
    args.setResult(BiggestFloat(sqrt(args.getFloat(0))))
  )
  template expose(name, body: untyped) =
    interpreter.implementRoutine("neominkguest", "mink", name, proc (args {.inject.}: VmArgs) =
      body
    )
  expose("setTitle"):
    session.setTitle(args.getString(0))
  expose("setWindowSize"):
    session.setWindowSize(int(args.getInt(0)), int(args.getInt(1)))
  expose("setResizable"):
    session.setResizable(args.getInt(0) != 0)
  expose("setApplicationId"):
    session.setApplicationId(args.getString(0))
  expose("setPersistentState"):
    session.setPersistentState(args.getInt(0) != 0)
  expose("log"):
    session.log(args)
  expose("quit"):
    session.requestQuit()
  expose("width"):
    args.setResult(BiggestInt(session.width))
  expose("height"):
    args.setResult(BiggestInt(session.height))
  expose("gamepadConnected"):
    args.setResult(session.gamepadConnected(int(args.getInt(0))))
  expose("gamepadDown"):
    args.setResult(session.gamepadButton(args.getString(0), int(args.getInt(1)), padHeld))
  expose("gamepadPressed"):
    args.setResult(session.gamepadButton(args.getString(0), int(args.getInt(1)), padPressed))
  expose("gamepadReleased"):
    args.setResult(session.gamepadButton(args.getString(0), int(args.getInt(1)), padReleased))
  expose("gamepadAxis"):
    args.setResult(BiggestFloat(session.gamepadAxis(args.getString(0), int(args.getInt(1)))))
  expose("keyDown"):
    args.setResult(session.keyDown(args.getString(0)))
  template jsonValue(args: VmArgs): JsonNode =
    session.lookupJson(int(args.getInt(0)), args.getString(1))
  expose("loadJson"):
    args.setResult(BiggestInt(session.loadJson(args.getString(0))))
  expose("freeJson"):
    session.freeJson(int(args.getInt(0)))
  expose("jsonKindRaw"):
    args.setResult(BiggestInt(jsonValue(args).valueKind()))
  expose("jsonSize"):
    args.setResult(BiggestInt(jsonValue(args).valueSize()))
  expose("jsonString"):
    args.setResult(jsonValue(args).getStr(args.getString(2)))
  expose("jsonInt"):
    args.setResult(jsonValue(args).getBiggestInt(args.getInt(2)))
  expose("jsonFloat"):
    args.setResult(jsonValue(args).getFloat(args.getFloat(2)))
  expose("jsonBool"):
    args.setResult(jsonValue(args).getBool(args.getInt(2) != 0))
  expose("readBytes"):
    args.setResult(session.readBytes(args.getString(0)))
  expose("readText"):
    args.setResult(session.readText(args.getString(0)))
  expose("len"):
    args.setResult(BiggestInt(args.getString(0).len))
  expose("toFloat"):
    args.setResult(BiggestFloat(args.getInt(0)))
  expose("toInt"):
    args.setResult(checkedInt(args.getFloat(0)))
  expose("clear"):
    session.clear(args)
  expose("fillRect"):
    session.fillRect(args)
  expose("setSmoothGraphics"):
    session.setSmoothGraphics(args.getInt(0) != 0)
  expose("smoothGraphicsActive"):
    args.setResult(session.smoothGraphicsActive())
  expose("fillCircle"):
    session.fillCircle(args)
  expose("strokeLine"):
    session.strokeLine(args)
  expose("loadSound"):
    args.setResult(BiggestInt(session.loadSound(args.getString(0))))
  expose("freeSound"):
    session.freeSound(int(args.getInt(0)))
  expose("playSound"):
    args.setResult(BiggestInt(session.playSound(int(args.getInt(0)), args.getFloat(1))))
  expose("stopVoice"):
    session.stopVoice(int(args.getInt(0)))
  expose("voicePaused"):
    args.setResult(session.voicePaused(int(args.getInt(0))))
  expose("pauseVoice"):
    args.setResult(session.setVoicePaused(int(args.getInt(0)), true))
  expose("resumeVoice"):
    args.setResult(session.setVoicePaused(int(args.getInt(0)), false))
  expose("voicePlaying"):
    args.setResult(session.voicePlaying(int(args.getInt(0))))
  expose("setVoiceVolume"):
    args.setResult(session.setVoiceVolume(int(args.getInt(0)), args.getFloat(1)))
  expose("loadSvgTexture"):
    args.setResult(BiggestInt(session.loadSvgTexture(args.getString(0), int(args.getInt(1)), int(args.getInt(2)))))
  expose("loadTexture"):
    args.setResult(BiggestInt(session.loadTexture(args.getString(0))))
  expose("setTextureFilter"):
    session.setTextureFilter(int(args.getInt(0)), args.getInt(1) != 0)
  expose("freeTexture"):
    session.freeTexture(int(args.getInt(0)))
  expose("textureWidth"):
    args.setResult(BiggestInt(session.textureWidth(int(args.getInt(0)))))
  expose("textureHeight"):
    args.setResult(BiggestInt(session.textureHeight(int(args.getInt(0)))))
  expose("drawTexture"):
    session.drawTexture(args)
  expose("drawTextureRegion"):
    session.drawTextureRegion(args)
  expose("mouseInside"):
    args.setResult(session.mousePointer().inside)
  expose("mouseX"):
    args.setResult(BiggestFloat(session.mousePointer().x))
  expose("mouseY"):
    args.setResult(BiggestFloat(session.mousePointer().y))
  expose("mouseWheelX"):
    args.setResult(BiggestFloat(session.mouseWheelX()))
  expose("mouseWheelY"):
    args.setResult(BiggestFloat(session.mouseWheelY()))
  expose("mouseDown"):
    args.setResult(session.mouseButtonState(args.getString(0), mouseHeld))
  expose("mousePressed"):
    args.setResult(session.mouseButtonState(args.getString(0), mouseBegan))
  expose("mouseReleased"):
    args.setResult(session.mouseButtonState(args.getString(0), mouseEnded))
  expose("isApplication"):
    args.setResult(session.application())
  expose("loadState"):
    args.setResult(session.loadState())
  expose("saveState"):
    session.saveState(args.getString(0))
  expose("drawText"):
    session.drawText(args)
  expose("loadFont"):
    args.setResult(BiggestInt(session.loadFont(args.getString(0))))
  expose("freeFont"):
    session.freeFont(int(args.getInt(0)))
  expose("measureFont"):
    args.setResult(BiggestFloat(session.measureFont(args)))
  expose("drawFont"):
    session.drawFont(args)
  expose("setTextInput"):
    session.setTextInput(args.getInt(0) != 0)
  expose("setTextInputArea"):
    session.setTextInputArea(args)
  expose("modifierDown"):
    args.setResult(session.modifierDown(args.getString(0)))
  expose("textCursorX"):
    args.setResult(BiggestFloat(session.textCursorX(args)))
  expose("textIndexAt"):
    args.setResult(BiggestInt(session.textIndexAt(args)))
  expose("setDrawClip"):
    session.setDrawClip(args)
  expose("resetDrawClip"):
    session.resetDrawClip()
  expose("saveTextDialogRaw"):
    args.setResult(BiggestInt(session.saveTextDialog(args.getString(0))))
  expose("openTextDialogRaw"):
    args.setResult(session.openTextDialog())
  expose("clipboardText"):
    args.setResult(session.clipboardText())
  expose("setClipboardText"):
    args.setResult(session.setClipboardText(args.getString(0)))
