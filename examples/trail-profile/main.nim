import mink, mink_assets, mink_ui

const
  graph: Bounds = (42, 103, 576, 170)
  paper: Color = (247, 243, 230)
  ink: Color = (45, 55, 58)
  green: Color = (62, 112, 82)
  focus: Color = (195, 104, 56)
  maxAltitude = 4000

var
  elevations: seq[int]
  selected, interval: int

proc load*() =
  var reader = initAssetReader(mink.readBytes("ridge.nmt"))
  var magic: string
  var version, count: int
  if not reader.readChunk(4, magic) or magic != "NMTR" or
      not reader.readU8(version) or version != 1 or
      not reader.readU16(interval) or interval notin 1..1000 or
      not reader.readU16(count) or count notin 2..96 or reader.remaining() != count * 2:
    mink.log("Invalid trail profile header")
    mink.quit()
    return
  for i in 0..<count:
    var height: int
    if not reader.readU16(height) or height > maxAltitude:
      mink.log("Invalid trail profile elevation")
      mink.quit()
      return
    elevations.add(height)

proc keyPressed*(key: string) =
  case key
  of "left": selected = max(0, selected - 1)
  of "right": selected = min(elevations.high, selected + 1)
  of "home": selected = 0
  of "end": selected = elevations.high
  of "escape": mink.quit()
  else: discard

proc keyRepeated*(key: string) =
  if key in ["left", "right"]: keyPressed(key)

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label("Trail Profile", 42, 28, 3, ink)
  label($(selected * interval) & " m along route   /   " & $elevations[selected] & " m elevation",
        42, 76, 1, ink)
  area(graph, (230, 234, 217))
  let stride = graph.w div elevations.len
  for i, elevation in elevations:
    let bar = max(1, elevation * graph.h div maxAltitude)
    area((graph.x + i * stride, graph.y + graph.h - bar, stride - 1, bar),
         if i == selected: focus else: green)
  label("Left / Right to inspect points", 42, 303, 1, ink)
