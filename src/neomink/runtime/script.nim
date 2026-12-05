import std/os
import compiler/[ast, lineinfos, msgs, nimeval, options, vm, vmdef]
import ../platform/display
import ../project/config
import ./session

type
  ScriptError* = object of CatchableError
  Callback* = enum
    load, keyPressed, keyReleased, keyRepeated, textEntered, textEditing, update, draw, shutdown
  Script* = object
    interpreter: Interpreter
    routines: array[Callback, PSym]

proc reportError(config: ConfigRef; info: TLineInfo; message: string;
                 severity: Severity) {.gcsafe.} =
  if severity == Error:
    raise newException(ScriptError, toFileLineCol(config, info) & " " & message)

proc openScript*(project: Project; session: Session): Script =
  let runtimeDir = getAppDir() / "runtime"
  let library = runtimeDir / "nim"
  let api = runtimeDir / "guest"
  if not fileExists(library / "system.nim") or not fileExists(api / "neomink.nim"):
    raise newException(ScriptError, "NeoMink runtime files are missing")
  result.interpreter = createInterpreter(project.entry, [library, api, project.root],
                                         registerOps = false)
  let interpreter = result.interpreter
  interpreter.registerErrorHook(reportError)
  template expose(name, body: untyped) =
    interpreter.implementRoutine("neominkguest", "neomink", name, proc (args {.inject.}: VmArgs) =
      body
    )
  expose("log"):
    log(args)
  expose("quit"):
    session.requestQuit()
  expose("width"):
    args.setResult(BiggestInt(session.width))
  expose("height"):
    args.setResult(BiggestInt(session.height))
  expose("keyDown"):
    args.setResult(session.keyDown(args.getString(0)))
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
  expose("loadSound"):
    args.setResult(BiggestInt(session.loadSound(args.getString(0))))
  expose("freeSound"):
    session.freeSound(int(args.getInt(0)))
  expose("playSound"):
    args.setResult(BiggestInt(session.playSound(int(args.getInt(0)), args.getFloat(1))))
  expose("stopVoice"):
    session.stopVoice(int(args.getInt(0)))
  expose("voicePlaying"):
    args.setResult(session.voicePlaying(int(args.getInt(0))))
  expose("setVoiceVolume"):
    args.setResult(session.setVoiceVolume(int(args.getInt(0)), args.getFloat(1)))
  expose("loadTexture"):
    args.setResult(BiggestInt(session.loadTexture(args.getString(0))))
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
  interpreter.evalScript()
  for callback in Callback:
    let routine = interpreter.selectRoutine($callback)
    if routine == nil:
      continue
    let signature = routine.typ
    let parameterType = case callback
      of update: tyFloat
      of keyPressed, keyReleased, keyRepeated, textEntered, textEditing: tyString
      else: tyNone
    let expected = if parameterType == tyNone: 1 else: 2
    if routine.kind != skProc or signature.len != expected or signature[0] != nil or
        (expected == 2 and signature[1].kind != parameterType):
      raise newException(ScriptError, "Invalid signature for " & $callback)
    result.routines[callback] = routine

proc invoke*(script: Script; callback: Callback; dt = 0.0; value = "") =
  let routine = script.routines[callback]
  if routine == nil:
    return
  try:
    if callback == update:
      discard script.interpreter.callRoutine(routine, [newFloatNode(nkFloatLit, dt)])
    elif callback in {keyPressed, keyReleased, keyRepeated, textEntered, textEditing}:
      discard script.interpreter.callRoutine(routine, [newStrNode(nkStrLit, value)])
    else:
      discard script.interpreter.callRoutine(routine, [])
  except ScriptError as err:
    raise newException(GameError, $callback & ": " & err.msg, err)
