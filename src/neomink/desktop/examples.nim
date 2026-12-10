import std/[os, tempfiles]
import ../project/publication

type
  ExampleCategory* = enum foundationCategory, shapeCategory, animationCategory, interfaceCategory, administrationCategory
  Example* = tuple[label, source, guide, manifest: string, assets: seq[tuple[name, content: string]]]

template example(category, folder, title: string; files: untyped = @[]; config = ""): Example =
  (title, staticRead("../../../examples/" & category & "/" & folder & "/main.nim"),
          staticRead("../../../examples/" & category & "/" & folder & "/README.md"), config, files)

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

const animation = [
  example("animation", "19-bounce", "19 Bounce"),
  example("animation", "20-keyboard-motion", "20 Keyboard motion"),
  example("animation", "21-pointer-follow", "21 Pointer follow"),
  example("animation", "22-orbits", "22 Orbits"),
  example("animation", "23-particles", "23 Particles"),
  example("animation", "24-animated-sprite", "24 Animated sprite"),
  example("animation", "25-overlap", "25 Simple collision"),
  example("animation", "26-paddle", "26 Paddle arcade"),
  example("animation", "27-audio-target", "27 Audio target",
          @[(name: "blip.wav", content: staticRead("../../../examples/animation/27-audio-target/assets/blip.wav"))]),
]

const interfaces = [
  example("interfaces", "28-buttons", "28 Buttons"),
  example("interfaces", "29-text-fields", "29 Text fields"),
  example("interfaces", "30-selectors", "30 Selectors and toggles"),
  example("interfaces", "31-form", "31 Forms"),
  example("interfaces", "32-scrollable-list", "32 Scrollable lists"),
  example("interfaces", "33-resizable-panels", "33 Resizable panels"),
  example("interfaces", "34-file-dialog", "34 File dialog",
          config = staticRead("../../../examples/interfaces/34-file-dialog/neomink.json")),
  example("interfaces", "35-image-viewer", "35 Image viewer",
          @[(name: "tiles.bmp", content: staticRead("../../../examples/interfaces/35-image-viewer/assets/tiles.bmp"))]),
  example("interfaces", "36-note-editor", "36 Mini note editor"),
]

const administration = [
  example("administration", "37-note-register", "37 Note register"),
  example("administration", "38-task-list", "38 Task list"),
  example("administration", "39-inventory", "39 Inventory"),
  example("administration", "40-csv-log", "40 CSV register",
          @[(name: "records.csv", content: staticRead("../../../examples/administration/40-csv-log/assets/records.csv"))]),
  example("administration", "41-json-viewer", "41 JSON viewer",
          @[(name: "project.json", content: staticRead("../../../examples/administration/41-json-viewer/assets/project.json"))]),
  example("administration", "42-text-transfer", "42 Text import and export",
          config = staticRead("../../../examples/administration/42-text-transfer/neomink.json")),
  example("administration", "43-preferences", "43 Persistent preferences"),
  example("administration", "44-resource-manager", "44 Resource manager",
          @[(name: "index.txt", content: staticRead("../../../examples/administration/44-resource-manager/assets/index.txt")),
            (name: "summary.txt", content: staticRead("../../../examples/administration/44-resource-manager/assets/summary.txt")),
            (name: "credits.txt", content: staticRead("../../../examples/administration/44-resource-manager/assets/credits.txt"))]),
  example("administration", "45-dashboard", "45 Management dashboard"),
]

proc examplesIn*(category: ExampleCategory): array[9, Example] =
  case category
  of foundationCategory: foundations
  of shapeCategory: shapes
  of animationCategory: animation
  of interfaceCategory: interfaces
  of administrationCategory: administration

proc createExampleCopy*(index: int; destination: string; category = foundationCategory): string =
  let target = absolutePath(expandTilde(destination)).normalizedPath()
  let selected = examplesIn(category)[index]
  let staged = createTempDir(".neomink-example-", "", target.parentDir)
  var published = false
  defer:
    if not published:
      removeDir(staged)
  writeFile(staged / "main.nim", selected.source)
  writeFile(staged / "README.md", selected.guide)
  if selected.manifest.len > 0: writeFile(staged / "neomink.json", selected.manifest)
  if selected.assets.len > 0:
    createDir(staged / "assets")
    for asset in selected.assets:
      writeFile(staged / "assets" / asset.name, asset.content)
  if publishDirectory(staged.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)
  published = true
  target
