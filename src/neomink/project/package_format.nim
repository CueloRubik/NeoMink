import std/[sets, strutils, tables]

type
  PackageError* = object of CatchableError
  ProjectContents* = object
    count*: int
    manifestName*, manifest*: string
    manifestOversized*: bool
  FileShape = tuple[name: string, directory: bool]
  PackagePaths* = object
    explicit: HashSet[string]
    layout: Table[string, FileShape]

const
  manifestNames* = ["neomink.json", "neoferret.json"]
  maxArchive* = 256 * 1024 * 1024
  maxFile* = 64 * 1024 * 1024
  maxFiles* = 4096
  packageMagic* = "NEOMINK1"
  localSignature* = "PK\x03\x04"
  centralSignature* = "PK\x01\x02"
  endSignature* = "PK\x05\x06"

proc reject*(message: string) {.noreturn.} =
  raise newException(PackageError, message)

proc registerPath*(paths: var PackagePaths; name: string; directory: bool) =
  const start = {'a'..'z', 'A'..'Z', '0'..'9', '_'}
  const rest = start + {'.', '-'}
  if name.len notin 1..240:
    reject("Package contains an unsupported path.")
  let parts = name.split('/')
  if parts.len > 32: reject("Package path is too deep.")
  let key = name.toLowerAscii()
  if key in paths.explicit: reject("Package contains duplicate paths.")
  if paths.explicit.len >= maxFiles: reject("Package contains too many paths.")
  paths.explicit.incl(key)
  var path = ""
  for index, part in parts:
    if part.len notin 1..63 or part[0] notin start:
      reject("Package contains an unsupported path.")
    for ch in part:
      if ch notin rest: reject("Package contains an unsupported path.")
    if index != 0: path.add('/')
    path.add(part)
    let shape: FileShape = (path, index < parts.high or directory)
    if paths.layout.mgetOrPut(path.toLowerAscii(), shape) != shape:
      reject("Package contains conflicting paths.")

proc requireMain*(paths: PackagePaths) =
  if paths.layout.getOrDefault("main.nim") != ("main.nim", false):
    reject("Package must contain main.nim at its root.")
