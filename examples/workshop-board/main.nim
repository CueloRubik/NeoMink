import mink, mink_ui

type Task = object
  title, note: string
  minutes: int
  ready: bool

const
  paper: Color = (245, 239, 222)
  ink: Color = (42, 52, 50)
  green: Color = (58, 108, 81)

var
  boardTitle: string
  tasks: seq[Task]
  selected: int

proc load*() =
  let board = mink.loadJson("board.json")
  boardTitle = mink.jsonString(board, "/title", "Workshop Board")
  if mink.jsonKind(board, "/tasks") == mink.jsonArray:
    for i in 0..<min(5, mink.jsonSize(board, "/tasks")):
      let path = "/tasks/" & $i
      tasks.add(Task(title: mink.jsonString(board, path & "/title", "Untitled task"),
                     note: mink.jsonString(board, path & "/note"),
                     minutes: clamp(mink.jsonInt(board, path & "/minutes"), 0, 1440),
                     ready: mink.jsonBool(board, path & "/ready")))
  mink.freeJson(board)

proc keyPressed*(key: string) =
  case key
  of "up": selected = max(0, selected - 1)
  of "down": selected = min(max(0, tasks.high), selected + 1)
  of "escape": mink.quit()
  else: discard

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label(boardTitle, 38, 26, 3, ink)
  for i, task in tasks:
    let y = 99 + i * 42
    area((38, y, 584, 36), if i == selected: (209, 222, 194) else: (233, 226, 204))
    mink.setDrawClip(50, y, 392, 36)
    label(task.title, 50, y + 8, 1, ink)
    mink.resetDrawClip()
    label($task.minutes & " min", 456, y + 8, 1, ink)
    label(if task.ready: "Ready" else: "Pending", 540, y + 8, 1, green)
  if tasks.len > 0:
    mink.setDrawClip(38, 323, 584, 32)
    label(tasks[selected].note, 38, 328, 1, ink)
    mink.resetDrawClip()
  else:
    label("No tasks in board.json", 38, 118, 1, ink)
