import std/[os, tempfiles]
import ../project/publication

type Example = tuple[label, source, guide: string]

template example(folder, title: string): Example =
  (title, staticRead("../../../examples/foundations/" & folder & "/main.nim"),
          staticRead("../../../examples/foundations/" & folder & "/README.md"))

const foundations* = [
  example("01-first-canvas", "01 First canvas"),
  example("02-coordinates", "02 Coordinates"),
  example("03-rgba-colors", "03 RGBA colors"),
  example("04-variables", "04 Variables"),
  example("05-conditions", "05 Conditions"),
  example("06-loops", "06 Loops"),
  example("07-functions", "07 Functions"),
  example("08-basic-input", "08 Basic input"),
  example("09-draw-update", "09 Draw and update"),
]

proc createExampleCopy*(index: int; destination: string): string =
  let target = absolutePath(expandTilde(destination)).normalizedPath()
  let selected = foundations[index]
  let staged = createTempDir(".neomink-example-", "", target.parentDir)
  var published = false
  defer:
    if not published:
      removeDir(staged)
  writeFile(staged / "main.nim", selected.source)
  writeFile(staged / "README.md", selected.guide)
  if publishDirectory(staged.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)
  published = true
  target
