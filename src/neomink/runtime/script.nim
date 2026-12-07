import std/os
import compiler/[ast, lineinfos, msgs, nimeval, options, vm, vmdef]
import ../project/config
import ./[guest_api, session]

type
  ScriptError* = object of CatchableError
  Callback* = enum
    configure, load, keyPressed, keyReleased, keyRepeated, textEntered, textEditing, update, draw, shutdown
  Script* = object
    interpreter: Interpreter
    routines: array[Callback, PSym]

proc reportError(config: ConfigRef; info: TLineInfo; message: string;
                 severity: Severity) {.gcsafe.} =
  # Nim suppresses diagnostics while probing expressions with compiles().
  if severity == Error and config.m.errorOutputs != {}:
    raise newException(ScriptError, toFileLineCol(config, info) & " " & message)

proc openScript*(project: Project; session: Session): Script =
  let runtimeDir = getAppDir() / "runtime"
  let library = runtimeDir / "nim"
  let api = runtimeDir / "guest"
  if not fileExists(library / "system.nim") or not fileExists(api / "mink.nim"):
    raise newException(ScriptError, "NeoMink runtime files are missing")
  result.interpreter = createInterpreter(project.entry, [library, api, project.root],
                                         registerOps = false)
  let interpreter = result.interpreter
  interpreter.registerErrorHook(reportError)
  registerGuestApi(interpreter, session)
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
