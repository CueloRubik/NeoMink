import std/[json, os, posix, strutils, tempfiles, unicode]
import ../project/selection

{.compile: "recent_linux.c".}
proc openRecent(path: cstring; lock: cint): cint {.importc: "neomink_open_recent", cdecl.}
proc replaceRecent(source, target: cstring): cint {.importc: "rename", header: "<stdio.h>".}

const
  recentLimit = 4
  pathLimit = 4096
  fileLimit = 32 * 1024

proc recentPath(): string =
  let configured = getEnv("XDG_CONFIG_HOME")
  let base = if configured.isAbsolute(): configured else: getHomeDir() / ".config"
  base / "neomink" / "recent-projects.json"

proc usablePath(path: string): bool =
  path.len in 1..pathLimit and '\0' notin path and validateUtf8(path) == -1 and path.isAbsolute()

proc readHistory(target: string): seq[string] =
  let fd = openRecent(target.cstring, 0)
  if fd < 0: return
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    return
  defer: input.close()
  try:
    var raw = newString(fileLimit + 1)
    raw.setLen(input.readBuffer(addr raw[0], raw.len))
    if raw.len > fileLimit or validateUtf8(raw) != -1: return
    let history = parseJson(raw)
    if history.kind != JArray: return
    for i in 0..<min(history.len, recentLimit):
      let path = history[i].getStr()
      if not usablePath(path): continue
      let selected = projectSelection(path.normalizedPath())
      if selected.len != 0 and selected notin result:
        result.add(selected)
  except CatchableError:
    discard

proc readRecent*(): seq[string] =
  readHistory(recentPath())

proc rememberRecent*(source: string) =
  if not usablePath(source): return
  let selected = projectSelection(source.normalizedPath())
  if selected.len == 0: return
  let target = recentPath()
  try:
    createDir(target.parentDir)
    let lock = openRecent((target & ".lock").cstring, 1)
    if lock < 0: return
    defer: discard posix.close(lock)
    var updated = @[selected]
    for path in readHistory(target):
      if updated.len == recentLimit: break
      if path != selected: updated.add(path)
    let encoded = $(%updated) & "\n"
    if encoded.len > fileLimit: return
    let (file, staged) = createTempFile(".neomink-recent-", "", target.parentDir)
    defer: discard tryRemoveFile(staged)
    try:
      file.write(encoded)
      file.flushFile()
    finally:
      file.close()
    discard replaceRecent(staged.cstring, target.cstring)
  except CatchableError:
    discard

proc recentLabels*(paths: openArray[string]): seq[string] =
  for path in paths:
    var label = ""
    for rune in path.extractFilename.runes:
      let value = int(rune)
      if value < 32 or value in 127..159 or rune.isWhiteSpace():
        label.add(' ')
      else:
        label.add($rune)
    label = strutils.strip(label).runeSubStr(0, 34)
    let prefix = if dirExists(path): "D" else: "P"
    result.add(prefix & (if label.len > 0: label else: "Project"))
