import std/[json, os, strutils, unicode]

type
  ProjectError* = object of CatchableError
  Project* = object
    root*, entry*, title*: string
    width*, height*: int
    applicationId*, stateId*: string
    resizable*, pixelGraphics*: bool

const manifestLimit* = 16_384

proc defaultProject*(): Project =
  Project(title: "NeoMink", width: 800, height: 450)

proc windowTitle*(name: string; fallback = "NeoMink"): string =
  if validateUtf8(name) != -1: return fallback
  for word in unicode.splitWhitespace(name):
    if result.len != 0 and result.len < 120: result.add(' ')
    for rune in word.runes:
      let text = $rune
      if result.len + text.len > 120:
        let trimmed = strutils.strip(result)
        return if trimmed.len == 0: fallback else: trimmed
      if rune.int > 31 and rune.int != 127: result.add(text)
  result = strutils.strip(result)
  if result.len == 0: result = fallback

proc validateWindow*(project: Project) =
  if project.title.len notin 1..120 or validateUtf8(project.title) != -1:
    raise newException(ProjectError, "Invalid window title")
  for ch in project.title:
    if ch < ' ' or ch == '\x7f':
      raise newException(ProjectError, "The title contains control characters")
  if project.width notin 1..4096 or project.height notin 1..4096:
    raise newException(ProjectError, "Dimensions must be between 1 and 4096")

proc validateProjectId*(id, message: string) =
  const word = {'a'..'z', '0'..'9'}
  if id.len notin 1..64 or id[0] notin word or id[^1] notin word:
    raise newException(ProjectError, message)
  for ch in id:
    if ch notin word + {'-'}:
      raise newException(ProjectError, message)

proc applyManifest*(project: var Project; source, versionKey: string) =
  if source.len > manifestLimit:
    raise newException(ProjectError, "Project manifest exceeds 16 KiB")
  let config = parseJson(source)
  if config.kind != JObject or config{versionKey}.getStr != "0.1.0":
    raise newException(ProjectError, "Project manifest must declare schema version 0.1.0")
  var application = false
  if config.hasKey("kind"):
    case config["kind"].getStr
    of "game": discard
    of "app": application = true
    else: raise newException(ProjectError, "kind must be game or app")
  var persistent = false
  if config.hasKey("persistentState"):
    if config["persistentState"].kind != JBool:
      raise newException(ProjectError, "persistentState must be a boolean")
    persistent = config["persistentState"].getBool
  project.applicationId = ""
  project.stateId = ""
  if application or persistent:
    let id = config{"id"}.getStr
    validateProjectId(id, if application: "Invalid application ID" else: "Invalid game state ID")
    project.applicationId = if application: id else: ""
    project.stateId = if application: id else: "game." & id
  if config.hasKey("resizable"):
    if config["resizable"].kind != JBool:
      raise newException(ProjectError, "resizable must be a boolean")
    project.resizable = config["resizable"].getBool
  if config.hasKey("graphics"):
    case config["graphics"].getStr
    of "smooth": project.pixelGraphics = false
    of "pixel": project.pixelGraphics = true
    else: raise newException(ProjectError, "graphics must be smooth or pixel")
  project.title = config{"title"}.getStr
  project.width = config{"width"}.getInt
  project.height = config{"height"}.getInt
  project.validateWindow()

proc projectMetadata*(project: Project): JsonNode =
  let kind = if project.applicationId.len == 0: "game" else: "app"
  result = %*{"title": project.title, "kind": kind, "id": project.applicationId,
              "width": project.width, "height": project.height, "resizable": project.resizable}
  if project.pixelGraphics: result["graphics"] = %"pixel"
  if kind == "game" and project.stateId.len != 0:
    result["id"] = %(project.stateId[5..^1])
    result["persistentState"] = %true

proc loadProject*(path: string; suggestedTitle = ""): Project =
  result = defaultProject()
  if suggestedTitle.len != 0: result.title = windowTitle(suggestedTitle)
  result.root = absolutePath(path)
  result.entry = result.root / "main.nim"
  if not dirExists(result.root) or not fileExists(result.entry):
    raise newException(ProjectError, "A folder containing main.nim is required")
  let canonical = result.root / "neomink.json"
  let legacy = result.root / "neoferret.json"
  let manifest = if fileExists(canonical): canonical else: legacy
  if not fileExists(manifest): return
  let file = open(manifest)
  defer: file.close()
  var source = newString(manifestLimit + 1)
  source.setLen(file.readBuffer(addr source[0], source.len))
  let versionKey = if manifest == canonical: "neomink" else: "neoferret"
  result.applyManifest(source, versionKey)


proc configureBuiltApplication*(project: var Project; name, id: string) =
  validateProjectId(id, "Invalid built application ID")
  if (project.applicationId.len != 0 and project.applicationId != id) or
      (project.stateId.len != 0 and project.stateId != id):
    raise newException(ProjectError, "The built application ID does not match the project state identity.")
  project.title = name
  project.applicationId = id
  project.stateId = id
  project.validateWindow()
