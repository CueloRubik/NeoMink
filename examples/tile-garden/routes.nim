import std/strutils
import mink_replay, mink_timing

type
  Course* = enum
    gardenCourse, canalCourse
  CourseRecords* = array[Course, ReplayRecord]

const
  courseHeader = "tile-garden-routes-v1\n"
  canalDivider = "\nroute:canal\n"

proc readCourseRecords*(text: string): CourseRecords =
  if not text.startsWith(courseHeader):
    result[gardenCourse] = parseReplayRecord(text)
    return
  let divider = text.find(canalDivider, courseHeader.len)
  if divider < 0:
    return
  result[gardenCourse] = parseReplayRecord(text[courseHeader.len ..< divider])
  result[canalCourse] = parseReplayRecord(text[divider + canalDivider.len ..< text.len])

proc formatCourseRecords*(records: CourseRecords): string =
  courseHeader & formatReplayRecord(records[gardenCourse]) & canalDivider &
    formatReplayRecord(records[canalCourse])

type
  DisplayOptions* = object
    minimap*, ghost*: bool
  GardenSave* = object
    display*: DisplayOptions
    records*: CourseRecords
    splits*: array[Course, seq[int]]

const
  settingsHeader = "tile-garden-settings-v1:"
  splitHeader = "tile-garden-splits-v1:"

proc parseSplits(text: string; finish: int): seq[int] =
  if text.len == 0 or text.len > 128 * 9 or finish <= 0:
    return
  var splits: seq[int]
  for cell in text.split(','):
    if cell.len == 0 or cell.len > 8 or splits.len == 128:
      return
    var value = 0
    for ch in cell:
      if ch notin {'0'..'9'}:
        return
      value = value * 10 + ord(ch) - ord('0')
    if value > maximumRunMillis or value > finish or (splits.len > 0 and value < splits[^1]):
      return
    splits.add(value)
  if splits.len > 0 and splits[^1] == finish:
    result = splits

proc formatSplits(splits: seq[int]): string =
  for index, time in splits:
    if index > 0: result.add(',')
    result.add($time)

proc parseGardenSave*(text: string): GardenSave =
  result.display = DisplayOptions(minimap: true, ghost: true)
  var records = text
  if text.startsWith(settingsHeader):
    let newline = text.find('\n')
    let first = settingsHeader.len
    if newline < 0:
      return
    if newline == first + 2 and text[first] in {'0', '1'} and text[first + 1] in {'0', '1'}:
      result.display.minimap = text[first] == '1'
      result.display.ghost = text[first + 1] == '1'
    records = text[newline + 1 ..< text.len]
  var splitLine = ""
  if records.startsWith(splitHeader):
    let newline = records.find('\n')
    if newline < 0:
      return
    splitLine = records[splitHeader.len ..< newline]
    records = records[newline + 1 ..< records.len]
  result.records = readCourseRecords(records)
  let divider = splitLine.find('|')
  if divider >= 0:
    result.splits[gardenCourse] = parseSplits(splitLine[0 ..< divider], result.records[gardenCourse].time)
    result.splits[canalCourse] = parseSplits(splitLine[divider + 1 ..< splitLine.len], result.records[canalCourse].time)

proc formatGardenSave*(save: GardenSave): string =
  settingsHeader & (if save.display.minimap: "1" else: "0") &
    (if save.display.ghost: "1" else: "0") & "\n" & splitHeader &
    formatSplits(save.splits[gardenCourse]) & "|" & formatSplits(save.splits[canalCourse]) &
    "\n" & formatCourseRecords(save.records)
