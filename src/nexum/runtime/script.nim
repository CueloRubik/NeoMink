import std/os
import compiler/[ast, lineinfos, msgs, nimeval, options, vm, vmdef]
import ../project/config
import ./session

const
  nimLib = findNimStdLibCompileTime()
  guestDir = currentSourcePath().parentDir.parentDir.parentDir.parentDir / "guest"

type
  ScriptError* = object of CatchableError
  Callback* = enum
    load, update, draw, shutdown
  Script* = object
    interpreter: Interpreter
    routines: array[Callback, PSym]

proc reportError(config: ConfigRef; info: TLineInfo; message: string;
                 severity: Severity) {.gcsafe.} =
  if severity == Error:
    raise newException(ScriptError, toFileLineCol(config, info) & " " & message)

proc openScript*(project: Project; session: Session): Script =
  result.interpreter = createInterpreter(project.entry, [nimLib, guestDir, project.root],
                                         registerOps = false)
  let interpreter = result.interpreter
  interpreter.registerErrorHook(reportError)
  template expose(name, body: untyped) =
    interpreter.implementRoutine("nexumguest", "nx", name, proc (args {.inject.}: VmArgs) =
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
  expose("clear"):
    session.clear(args)
  expose("fillRect"):
    session.fillRect(args)
  interpreter.evalScript()
  for callback in Callback:
    let routine = interpreter.selectRoutine($callback)
    if routine == nil:
      continue
    let signature = routine.typ
    let expected = if callback == update: 2 else: 1
    if routine.kind != skProc or signature.len != expected or signature[0] != nil or
        (callback == update and signature[1].kind != tyFloat):
      raise newException(ScriptError, "Firma inválida de " & $callback)
    result.routines[callback] = routine

proc invoke*(script: Script; callback: Callback; dt = 0.0) =
  let routine = script.routines[callback]
  if routine == nil:
    return
  try:
    if callback == update:
      let arg = newNode(nkFloatLit)
      arg.floatVal = dt
      discard script.interpreter.callRoutine(routine, [arg])
    else:
      discard script.interpreter.callRoutine(routine, [])
  except ScriptError as err:
    raise newException(GameError, $callback & ": " & err.msg, err)
