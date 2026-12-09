import std/[os, strutils]
import ../project/[config, packages]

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

proc projectFolder*(source: string): string =
  if dirExists(source) and fileExists(source / "main.nim"):
    return source
  if source.extractFilename == "main.nim" and fileExists(source) and not symlinkExists(source):
    return source.parentDir

proc superviseWorker*(command: openArray[string]; limits: WorkerLimits): int =
  let arguments = allocCStringArray(command)
  defer: deallocCStringArray(arguments)
  var error: cint
  result = int(superviseChild(arguments, cint(limits.timeout), cint(limits.memoryMiB), addr error))
  if error != 0:
    stderr.writeLine("NF06 Could not start or supervise the project worker: " & osErrorMsg(OSErrorCode(error)))
  elif result == 124 and limits.timeout != 0:
    stderr.writeLine("Project exceeded the " & $limits.timeout & "s runtime limit.")

proc runTrusted*(selection: string; limits = WorkerLimits()): int =
  let source = absolutePath(expandTilde(selection))
  var folder = projectFolder(source)
  var extracted = ""
  defer:
    if extracted.len != 0: cleanupPackage(extracted)
  if folder.len == 0 and isPackagePath(source) and not dirExists(source):
    extracted = unpackPackage(source)
    folder = extracted
  if folder.len == 0:
    raise newException(ProjectError, "Open main.nim, a folder containing it, or a .mink package.")
  superviseWorker([getAppFilename(), "--run-worker", "--trusted", folder], limits)
