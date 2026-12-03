import std/[json, os, unicode]

type
  ProjectError* = object of CatchableError
  Project* = object
    root*, entry*, title*: string
    width*, height*: int
    applicationId*: string

proc loadProject*(path: string): Project =
  result = Project(root: absolutePath(path), title: "NeoFerret", width: 800, height: 450)
  result.entry = result.root / "main.nim"
  if not dirExists(result.root) or not fileExists(result.entry):
    raise newException(ProjectError, "Se requiere una carpeta con main.nim")
  let manifest = result.root / "neoferret.json"
  if not fileExists(manifest):
    return
  if getFileSize(manifest) > 16_384:
    raise newException(ProjectError, "neoferret.json supera 16 KiB")
  let config = parseFile(manifest)
  if config.kind != JObject or config{"neoferret"}.getStr != "0.1.0":
    raise newException(ProjectError, "neoferret.json requiere neoferret = 0.1.0")
  if config.hasKey("kind"):
    case config["kind"].getStr
    of "game": discard
    of "app":
      let id = config{"id"}.getStr
      const word = {'a'..'z', '0'..'9'}
      if id.len notin 1..64 or id[0] notin word or id[^1] notin word:
        raise newException(ProjectError, "Identificador de aplicación inválido")
      for ch in id:
        if ch notin word + {'-'}:
          raise newException(ProjectError, "Identificador de aplicación inválido")
      result.applicationId = id
    else:
      raise newException(ProjectError, "kind debe ser game o app")
  result.title = config{"title"}.getStr
  result.width = config{"width"}.getInt
  result.height = config{"height"}.getInt
  if result.title.len notin 1..120 or validateUtf8(result.title) != -1:
    raise newException(ProjectError, "Título de ventana inválido")
  for ch in result.title:
    if ch < ' ' or ch == '\x7f':
      raise newException(ProjectError, "El título contiene caracteres de control")
  if result.width notin 1..4096 or result.height notin 1..4096:
    raise newException(ProjectError, "Las dimensiones deben estar entre 1 y 4096")
