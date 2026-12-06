import std/strutils
import mink_replay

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

const settingsHeader = "tile-garden-settings-v1:"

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
  result.records = readCourseRecords(records)

proc formatGardenSave*(save: GardenSave): string =
  settingsHeader & (if save.display.minimap: "1" else: "0") &
    (if save.display.ghost: "1" else: "0") & "\n" & formatCourseRecords(save.records)
