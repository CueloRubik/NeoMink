import std/[algorithm, os, strutils, unicode]

const entryLimit = 4096
const resultLimit* = 8

proc projectFiles*(root: string): seq[string] =
  var pending = @[(path: "", depth: 0)]
  var cursor = 0
  var inspected = 0
  while cursor < pending.len and inspected < entryLimit:
    let directory = pending[cursor]
    inc cursor
    if directory.path.len > 0 and symlinkExists(root / directory.path): continue
    for kind, name in walkDir(root / directory.path, relative = true, checkDir = false):
      inc inspected
      if name.len > 0 and name[0] != '.' and validateUtf8(name) == -1:
        let path = directory.path / name
        if kind == pcFile: result.add(path)
        elif kind == pcDir and directory.depth < 12:
          pending.add((path, directory.depth + 1))
      if inspected >= entryLimit: break
  result.sort(system.cmp[string])

proc findFiles*(paths: openArray[string]; input: string): seq[string] =
  let query = unicode.toLower(strutils.strip(input))
  var matches: seq[tuple[score: int, path: string]]
  for path in paths:
    let relative = unicode.toLower(path)
    let name = relative.extractFilename
    let rank =
      if query.len == 0: 0
      elif name == query or relative == query: 0
      elif name.startsWith(query): 1
      elif query in name: 2
      elif query in relative: 3
      else: continue
    matches.add((rank, path))
  matches.sort(proc(a, b: (int, string)): int = cmp(a, b))
  for i in 0..<min(matches.len, resultLimit):
    result.add(matches[i].path)
