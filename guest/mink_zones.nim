import mink, mink_csv

type
  Zone* = object
    id*: string
    x*, y*, w*, h*: int
  ZoneMap* = object
    zones: seq[Zone]
  ZoneTracker* = object
    map: ZoneMap
    inside: seq[bool]
  ZoneTransitionKind* = enum
    zoneEntered, zoneExited
  ZoneTransition* = object
    id*: string
    kind*: ZoneTransitionKind

const
  zoneLimit = 128
  coordinateLimit = 1048576

proc zoneCount*(map: ZoneMap): int = map.zones.len

proc zoneAt*(map: ZoneMap; index: int): Zone =
  doAssert index >= 0 and index < map.zoneCount(), "Zone index out of range"
  map.zones[index]

proc validId(id: string): bool =
  if system.len(id) < 1 or system.len(id) > 32 or id[0] notin {'a'..'z'}:
    return false
  for ch in id:
    if ch notin {'a'..'z', '0'..'9', '-'}:
      return false
  true

proc coordinate(text: string): int =
  doAssert system.len(text) > 0 and system.len(text) <= 7, "Invalid zone coordinate"
  for ch in text:
    doAssert ch in {'0'..'9'}, "Invalid zone coordinate"
    result = result * 10 + ord(ch) - ord('0')
  doAssert result <= coordinateLimit, "Zone coordinate out of range"

proc parseZones*(source: string): ZoneMap =
  let table = parseCsv(source)
  doAssert table.ok(), "Zone CSV: " & table.error
  doAssert table.columnCount() == 5 and table.rowCount() <= zoneLimit + 1 and
    table.cell(0, 0) == "id" and table.cell(0, 1) == "x" and table.cell(0, 2) == "y" and
    table.cell(0, 3) == "w" and table.cell(0, 4) == "h", "Expected zone columns id,x,y,w,h (up to 128 zones)"
  for row in 1 ..< table.rowCount():
    let id = table.cell(row, 0)
    doAssert validId(id), "Invalid zone ID at row " & $(row + 1)
    for zone in result.zones:
      doAssert zone.id != id, "Duplicate zone ID: " & id
    let x = coordinate(table.cell(row, 1))
    let y = coordinate(table.cell(row, 2))
    let w = coordinate(table.cell(row, 3))
    let h = coordinate(table.cell(row, 4))
    doAssert w > 0 and h > 0 and x + w <= coordinateLimit and y + h <= coordinateLimit,
      "Invalid zone bounds: " & id
    result.zones.add(Zone(id: id, x: x, y: y, w: w, h: h))

proc loadZones*(path: string): ZoneMap =
  parseZones(mink.readText(path))

proc initZoneTracker*(map: ZoneMap): ZoneTracker =
  ZoneTracker(map: map, inside: newSeq[bool](map.zoneCount()))

proc resetZones*(tracker: var ZoneTracker) =
  for index in 0 ..< tracker.inside.len:
    tracker.inside[index] = false

proc sampleZones*(tracker: var ZoneTracker; x, y, w, h: float): seq[ZoneTransition] =
  let bound = mink.toFloat(coordinateLimit)
  let right = x + w
  let bottom = y + h
  doAssert x >= -bound and y >= -bound and right <= bound and bottom <= bound and
    w > 0.0 and h > 0.0 and right > x and bottom > y, "Invalid zone tracker rectangle"
  for index, zone in tracker.map.zones:
    let overlaps = x < mink.toFloat(zone.x + zone.w) and right > mink.toFloat(zone.x) and
      y < mink.toFloat(zone.y + zone.h) and bottom > mink.toFloat(zone.y)
    if overlaps != tracker.inside[index]:
      tracker.inside[index] = overlaps
      let kind = if overlaps: zoneEntered else: zoneExited
      result.add(ZoneTransition(id: zone.id, kind: kind))
