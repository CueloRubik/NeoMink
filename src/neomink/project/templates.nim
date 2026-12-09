import std/[json, os, posix, strutils, sysrand]

import ./[config, publication]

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

proc starterConfiguration(starter: Starter; basename: string): string =
  if not starter.application and starter.guide.len == 0: return ""
  let title = $(%windowTitle(basename, "New project"))
  result = "\n\nproc configure*() =\n  mink.setTitle(" & title & ")\n" &
           "  mink.setWindowSize(640, 360)\n"
  if starter.application:
    var random: array[8, byte]
    if not urandom(random): raise newException(TemplateError, "Could not generate an application ID.")
    let prefix = projectId(basename)
    var id = prefix[0..min(prefix.high, 46)] & "-"
    for octet in random: id.add(octet.toHex(2).toLowerAscii())
    result.add("  mink.setApplicationId(" & $(%id) & ")\n  mink.setPersistentState(true)\n")
  if starter.guide.len != 0: result.add("  mink.setResizable(true)\n")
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

  writeFile(staged / "main.nim", starter.source &
    starterConfiguration(starter, target.extractFilename))
  if starter.guide.len != 0:
    writeFile(staged / "README.md", starter.guide)
  if starter.assets.len != 0:
    createDir(staged / "assets")
    for asset in starter.assets:
      writeFile(staged / "assets" / asset.name, asset.content)
  if publishDirectory(staged.cstring, target.cstring) != 0:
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
