import std/[os, strutils]
import ../project/[config, packages, selection]

{.compile: "worker_linux.c".}
proc superviseChild(args: cstringArray; timeout, memory: cint; error: ptr cint): cint
  {.importc: "neomink_supervise", cdecl.}

type
  WorkerLimits* = object
    timeout*, memoryMiB*: int
  RunOptions* = object
    source*: string
    limits*: WorkerLimits
  RunArgumentError* = object of CatchableError

const runUsage* = "Usage: neomink run --trusted [--timeout SECONDS] [--memory-mib MIB] <project>"

proc parseLimit(text, option: string; first, last: int): int =
  try:
    result = parseInt(text)
  except ValueError:
    result = -1
  if result notin first..last:
    raise newException(RunArgumentError, option & " must be between " & $first & " and " & $last)

proc parseRunOptions*(args: openArray[string]): RunOptions =
  var trusted, endOfOptions = false
  var index = 0
  while index < args.len:
    let arg = args[index]
    inc index
    if not endOfOptions and arg == "--":
      endOfOptions = true
    elif not endOfOptions and arg == "--trusted":
      trusted = true
    elif not endOfOptions and arg.startsWith("--"):
      let parts = arg.split('=', maxsplit = 1)
      if parts[0] notin ["--timeout", "--memory-mib"]:
        raise newException(RunArgumentError, runUsage)
      var value: string
      if parts.len == 2:
        value = parts[1]
      else:
        if index == args.len: raise newException(RunArgumentError, runUsage)
        value = args[index]
        inc index
      if parts[0] == "--timeout":
        result.limits.timeout = parseLimit(value, parts[0], 1, 86400)
      else:
        result.limits.memoryMiB = parseLimit(value, parts[0], 128, 16384)
    elif result.source.len == 0 and arg.len != 0:
      result.source = arg
    else:
      raise newException(RunArgumentError, runUsage)

  if not trusted or result.source.len == 0:
    raise newException(RunArgumentError, runUsage)

proc superviseWorker*(command: openArray[string]; limits: WorkerLimits): int =
  let arguments = allocCStringArray(command)
  defer: deallocCStringArray(arguments)
  var error: cint
  result = int(superviseChild(arguments, cint(limits.timeout), cint(limits.memoryMiB), addr error))
  if error != 0:
    stderr.writeLine("NF06 Could not start or supervise the project worker: " & osErrorMsg(OSErrorCode(error)))
  elif result == 124 and limits.timeout != 0:
    stderr.writeLine("Project exceeded the " & $limits.timeout & "s runtime limit.")

proc runTrusted*(selection: string; limits = WorkerLimits();
                 applicationId = ""; applicationName = ""; icon = ""): int =
  let selected = locateProject(selection)
  if selected.kind == missingSource:
    raise newException(ProjectError, "Open main.nim, a folder containing it, or a .mink package.")
  let extracted = if selected.kind == packageSource: unpackPackage(selected.path) else: ""
  defer:
    if extracted.len != 0: cleanupPackage(extracted)
  let folder = if extracted.len > 0: extracted else: selected.path
  let basename = selected.path.extractFilename
  let title = if selected.kind == packageSource: basename.splitFile.name else: basename
  let command = @[getAppFilename(), "--run-worker", "--trusted", folder]
  if applicationId.len != 0:
    superviseWorker(command & @[applicationName, applicationId, icon], limits)
  else:
    superviseWorker(command & @[title], limits)
