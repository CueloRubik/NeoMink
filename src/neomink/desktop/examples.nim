import std/[os, tempfiles]
import ../project/publication

type Example = tuple[label, source, guide: string]

template example(category, folder, title: string): Example =
  (title, staticRead("../../../examples/" & category & "/" & folder & "/main.nim"),
          staticRead("../../../examples/" & category & "/" & folder & "/README.md"))

const foundations* = [
  example("foundations", "01-first-canvas", "01 First canvas"),
  example("foundations", "02-coordinates", "02 Coordinates"),
  example("foundations", "03-rgba-colors", "03 RGBA colors"),
  example("foundations", "04-variables", "04 Variables"),
  example("foundations", "05-conditions", "05 Conditions"),
  example("foundations", "06-loops", "06 Loops"),
  example("foundations", "07-functions", "07 Functions"),
  example("foundations", "08-basic-input", "08 Basic input"),
  example("foundations", "09-draw-update", "09 Draw and update"),
]

const shapes* = [
  example("shapes", "10-lines-grid", "10 Lines and grid"),
  example("shapes", "11-rectangles", "11 Rectangles"),
  example("shapes", "12-circles", "12 Circles"),
  example("shapes", "13-polygons", "13 Polygons"),
  example("shapes", "14-geometric-pattern", "14 Geometric pattern"),
  example("shapes", "15-layers", "15 Layers and transparency"),
  example("shapes", "16-approximate-curves", "16 Approximating curves"),
  example("shapes", "17-mosaics", "17 Mosaics"),
  example("shapes", "18-generative-composition", "18 Generative composition"),
]

proc createExampleCopy*(index: int; destination: string; shapesCategory = false): string =
  let target = absolutePath(expandTilde(destination)).normalizedPath()
  let selected = if shapesCategory: shapes[index] else: foundations[index]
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
