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
