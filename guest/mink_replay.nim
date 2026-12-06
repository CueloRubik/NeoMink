import mink, mink_csv, mink_timing

type
  ReplayPoint = object
    ms, qx, qy: int
  ReplayTrack* = object
    points: seq[ReplayPoint]
    overflowed: bool
  ReplayRecord* = object
    time*: int
    track*: ReplayTrack
  ReplayPosition* = tuple[x, y: float]

const
  sampleLimit = 1200
  sampleInterval = 50
  coordinateLimit = 1048576
  precision = 4
  positionLimit = coordinateLimit * precision
  signature = "mink-ghost-v1"

proc recordReplayPoint*(track: var ReplayTrack; ms: int; x, y: float; final = false) =
  doAssert ms >= 0 and ms <= maximumRunMillis, "Replay timestamp out of range"
  let bound = mink.toFloat(coordinateLimit)
  doAssert x >= 0.0 and x <= bound and y >= 0.0 and y <= bound, "Replay position out of range"
  if track.overflowed:
    return
  if track.points.len == 0:
    doAssert ms == 0, "A replay must begin at time zero"
  else:
    let elapsed = ms - track.points[^1].ms
    doAssert elapsed >= 0, "Replay timestamps must be ordered"
    if elapsed < sampleInterval and not final:
      return
  let point = ReplayPoint(ms: ms, qx: mink.toInt(x * 4.0 + 0.5),
                          qy: mink.toInt(y * 4.0 + 0.5))
  if track.points.len > 0 and track.points[^1].ms == ms:
    track.points[^1] = point
  elif track.points.len < sampleLimit:
    track.points.add(point)
  else:
    track = ReplayTrack(overflowed: true)

proc replayPointCount*(track: ReplayTrack): int = track.points.len

proc positionAt*(track: ReplayTrack; ms: int): ReplayPosition =
  doAssert track.points.len > 0, "Cannot seek an empty replay"
  let time = min(max(ms, 0), track.points[^1].ms)
  var low = 0
  var high = track.points.len - 1
  while low < high:
    let mid = (low + high) div 2
    if track.points[mid].ms < time:
      low = mid + 1
    else:
      high = mid
  let right = track.points[low]
  if low == 0 or time == right.ms:
    return (mink.toFloat(right.qx) / 4.0, mink.toFloat(right.qy) / 4.0)
  let left = track.points[low - 1]
  let ratio = mink.toFloat(time - left.ms) / mink.toFloat(right.ms - left.ms)
  ((mink.toFloat(left.qx) + ratio * mink.toFloat(right.qx - left.qx)) / 4.0,
   (mink.toFloat(left.qy) + ratio * mink.toFloat(right.qy - left.qy)) / 4.0)

proc number(text: string; limit: int): int =
  if system.len(text) == 0 or system.len(text) > 8:
    return -1
  for ch in text:
    if ch notin {'0'..'9'}:
      return -1
    result = result * 10 + ord(ch) - ord('0')
  if result > limit:
    result = -1

proc parseReplayRecord*(text: string): ReplayRecord =
  let previous = parseTimeRecord(text)
  if previous > 0:
    return ReplayRecord(time: previous)
  if system.len(text) > 65536:
    return
  let table = parseCsv(text)
  if not table.ok() or table.columnCount() != 3 or table.rowCount() < 3 or
      table.rowCount() > sampleLimit + 1 or table.cell(0, 0) != signature or table.cell(0, 2) != "0":
    return
  let elapsed = number(table.cell(0, 1), maximumRunMillis)
  if elapsed <= 0:
    return
  var track: ReplayTrack
  var previousMs = -1
  for row in 1 ..< table.rowCount():
    let ms = number(table.cell(row, 0), elapsed)
    let qx = number(table.cell(row, 1), positionLimit)
    let qy = number(table.cell(row, 2), positionLimit)
    if ms <= previousMs or (row == 1 and ms != 0) or qx < 0 or qy < 0:
      return
    track.points.add(ReplayPoint(ms: ms, qx: qx, qy: qy))
    previousMs = ms
  if previousMs == elapsed:
    result = ReplayRecord(time: elapsed, track: track)

proc loadReplayRecord*(): ReplayRecord =
  parseReplayRecord(mink.loadState())

proc formatReplayRecord*(record: ReplayRecord): string =
  if record.time == 0:
    return ""
  doAssert record.time > 0 and record.time <= maximumRunMillis, "Replay time out of range"
  if record.track.points.len < 2 or record.track.points[^1].ms != record.time:
    return "mink-time-v1:" & $record.time
  result = signature & "," & $record.time & ",0\n"
  for point in record.track.points:
    result.add($point.ms & "," & $point.qx & "," & $point.qy & "\n")

proc saveReplayRecord*(milliseconds: int; track: ReplayTrack) =
  doAssert milliseconds > 0, "Replay time must be positive"
  mink.saveState(formatReplayRecord(ReplayRecord(time: milliseconds, track: track)))
