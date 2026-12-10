import mink

var title, stage: string
var count = 0

proc load*() =
  let data = mink.loadJson("project.json")
  title = mink.jsonString(data, "/project/title", "Untitled")
  stage = mink.jsonString(data, "/project/stage", "Unscheduled")
  count = mink.jsonInt(data, "/project/records", 0)
  mink.freeJson(data)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("JSON viewer", 80, 55, 2, 225, 229, 233, 255)
  mink.drawText("Title: " & title, 85, 129, 2, 128, 182, 160, 255)
  mink.drawText("Stage: " & stage, 85, 185, 2, 225, 229, 233, 255)
  mink.drawText("Records: " & $count, 85, 241, 2, 225, 229, 233, 255)
