import std/[json, os, posix, strutils, unicode]

{.compile: "template_linux.c".}
proc publishProject(staged, destination: cstring): cint
  {.importc: "neomink_publish_project", cdecl.}

type
  TemplateError* = object of CatchableError
  Starter = object
    name, label, source, guide: string
    application: bool
    assets: seq[tuple[name, content: string]]

const
  starters = [
    Starter(name: "game", label: "Game", source: staticRead("templates/game/main.nim")),
    Starter(name: "app", label: "Application", application: true,
            source: staticRead("templates/app/main.nim")),
    Starter(name: "targets", label: "Target Trail",
            source: staticRead("templates/targets/main.nim"),
            guide: staticRead("templates/targets/README.md")),
    Starter(name: "pages", label: "Read Pages", application: true,
            source: staticRead("templates/pages/main.nim"),
            guide: staticRead("templates/pages/README.md"),
            assets: @[
              ("welcome.txt", staticRead("templates/pages/assets/welcome.txt")),
              ("resources.txt", staticRead("templates/pages/assets/resources.txt")),
              ("next.txt", staticRead("templates/pages/assets/next.txt")),
            ]),
  ]

proc templateLabels*(): seq[string] =
  for starter in starters:
    result.add(starter.label)

proc projectId(name: string): string =
  var separate = false
  for ch in name.toLowerAscii():
    if ch in {'a'..'z', '0'..'9'}:
      if separate and result.len > 0:
        if result.len == 47: break
        result.add('-')
      result.add(ch)
      separate = false
      if result.len == 48: break
    else:
      separate = true
  if result.len == 0: return "project"
  if result.len == 1: result = "project-" & result

proc titleFor(name: string): string =
  if validateUtf8(name) != -1: return "New project"
  for word in unicode.splitWhitespace(name):
    if result.len != 0 and result.len < 120: result.add(' ')
    for rune in word.runes:
      let text = $rune
      if result.len + text.len > 120: return strutils.strip(result)
      if rune.int > 31 and rune.int != 127: result.add(text)
  result = strutils.strip(result)
  if result.len == 0: result = "New project"

proc createProject*(index: int; path: string): string =
  let starter = starters[index]
  let target = absolutePath(expandTilde(path))
  var staged = target.parentDir / ".neomink-project-XXXXXX"
  if mkdtemp(cast[cstring](addr staged[0])) == nil:
    raiseOSError(osLastError(), target.parentDir)
  var published = false
  defer:
    if not published:
      try: removeDir(staged)
      except OSError: discard

  writeFile(staged / "main.nim", starter.source)
  if starter.application or starter.guide.len != 0:
    let basename = target.extractFilename
    var manifest = %*{
      "neomink": "0.1.0", "id": projectId(basename), "version": "0.1.0",
      "title": titleFor(basename), "width": 640, "height": 360,
      "maintainer": "NeoMink Team <games@example.org>"
    }
    if starter.application: manifest["kind"] = %"app"
    if starter.guide.len != 0: manifest["resizable"] = %true
    writeFile(staged / "neomink.json", manifest.pretty() & "\n")
  if starter.guide.len != 0:
    writeFile(staged / "README.md", starter.guide)
  if starter.assets.len != 0:
    createDir(staged / "assets")
    for asset in starter.assets:
      writeFile(staged / "assets" / asset.name, asset.content)
  if publishProject(staged.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)
  published = true
  target

const newUsage* = "Usage: neomink new [--app | --template NAME] <new-folder>\n" &
                  "       neomink new --list-templates"

proc newProject*(args: openArray[string]): string =
  var index, selected = 0
  var path = ""
  var mode, list, endOptions = false
  while index < args.len:
    let arg = args[index]
    inc index
    if not endOptions and arg == "--":
      endOptions = true
    elif not endOptions and arg.startsWith("-"):
      if mode: raise newException(TemplateError, newUsage)
      mode = true
      let flag = arg.split('=', maxsplit = 1)
      if flag.len == 2 and flag[0] != "--template":
        raise newException(TemplateError, newUsage)
      case flag[0]
      of "--app": selected = 1
      of "--list-templates": list = true
      of "--template":
        var name: string
        if flag.len == 2:
          name = flag[1]
        else:
          if index == args.len: raise newException(TemplateError, newUsage)
          name = args[index]
          inc index
        selected = -1
        for candidate, starter in starters:
          if starter.name == name:
            selected = candidate
            break
        if selected < 0: raise newException(TemplateError, "Unknown project template: " & name)
      else: raise newException(TemplateError, newUsage)
    elif path.len == 0 and arg.len != 0:
      path = arg
    else: raise newException(TemplateError, newUsage)

  if list and path.len == 0:
    for starter in starters: echo starter.name & ": " & starter.label
  elif not list and path.len != 0:
    result = createProject(selected, path)
  else: raise newException(TemplateError, newUsage)
