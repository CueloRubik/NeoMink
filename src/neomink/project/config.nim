import std/[json, os, unicode]

type
  ProjectError* = object of CatchableError
  Project* = object
    root*, entry*, title*: string
    width*, height*: int
    applicationId*: string
    resizable*: bool

proc loadProject*(path: string): Project =
  result = Project(root: absolutePath(path), title: "NeoMink", width: 800, height: 450)
  result.entry = result.root / "main.nim"
  if not dirExists(result.root) or not fileExists(result.entry):
    raise newException(ProjectError, "A folder containing main.nim is required")
  let canonical = result.root / "neomink.json"
  let legacy = result.root / "neoferret.json"
  let manifest = if fileExists(canonical): canonical else: legacy
  let versionKey = if manifest == canonical: "neomink" else: "neoferret"
  if not fileExists(manifest):
    return
  if getFileSize(manifest) > 16_384:
    raise newException(ProjectError, "Project manifest exceeds 16 KiB")
  let config = parseFile(manifest)
  if config.kind != JObject or config{versionKey}.getStr != "0.1.0":
    raise newException(ProjectError, "Project manifest must declare schema version 0.1.0")
  if config.hasKey("kind"):
    case config["kind"].getStr
    of "game": discard
    of "app":
      let id = config{"id"}.getStr
      const word = {'a'..'z', '0'..'9'}
      if id.len notin 1..64 or id[0] notin word or id[^1] notin word:
        raise newException(ProjectError, "Invalid application ID")
      for ch in id:
        if ch notin word + {'-'}:
          raise newException(ProjectError, "Invalid application ID")
      result.applicationId = id
    else:
      raise newException(ProjectError, "kind must be game or app")
  if config.hasKey("resizable"):
    if config["resizable"].kind != JBool:
      raise newException(ProjectError, "resizable must be a boolean")
    result.resizable = config["resizable"].getBool
  result.title = config{"title"}.getStr
  result.width = config{"width"}.getInt
  result.height = config{"height"}.getInt
  if result.title.len notin 1..120 or validateUtf8(result.title) != -1:
    raise newException(ProjectError, "Invalid window title")
  for ch in result.title:
    if ch < ' ' or ch == '\x7f':
      raise newException(ProjectError, "The title contains control characters")
  if result.width notin 1..4096 or result.height notin 1..4096:
    raise newException(ProjectError, "Dimensions must be between 1 and 4096")
