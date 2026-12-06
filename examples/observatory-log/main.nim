import mink, mink_csv, mink_ui

const
  paper: Color = (244, 239, 224)
  ink: Color = (40, 56, 59)
  muted: Color = (71, 93, 92)
  columnX = [40, 125, 341, 449]
  columnWidth = [70, 201, 93, 251]

var
  table: CsvTable
  heading, message: string
  rows: seq[int]
  page, pageSize: int
  reviewOnly: bool

proc rebuildRows() =
  rows.setLen(0)
  for row in 1..<table.rowCount():
    if not reviewOnly or table.cell(row, 2) == "Review": rows.add(row)
  page = 0

proc load*() =
  let layout = mink.loadJson("layout.json")
  heading = mink.jsonString(layout, "/title", "Observatory Log")
  let file = mink.jsonString(layout, "/data", "observations.csv")
  let separator = mink.jsonString(layout, "/delimiter", ",")
  pageSize = clamp(mink.jsonInt(layout, "/pageSize", 8), 1, 8)
  mink.freeJson(layout)
  if system.len(separator) != 1:
    message = "Use a single CSV delimiter in layout.json"
    return
  table = parseCsv(mink.readBytes(file), separator[0])
  if not table.ok():
    message = table.error & " at byte " & $table.errorOffset
  elif table.columnCount() != 4 or table.rowCount() < 1:
    message = "Expected a header and four columns"
  else:
    rebuildRows()

proc lastPage(): int =
  max(0, (rows.len - 1) div pageSize)

proc keyPressed*(key: string) =
  if key == "escape":
    mink.quit()
    return
  if system.len(message) > 0: return
  case key
  of "left", "pageup": page = max(0, page - 1)
  of "right", "pagedown": page = min(lastPage(), page + 1)
  of "home": page = 0
  of "end": page = lastPage()
  of "space":
    reviewOnly = not reviewOnly
    rebuildRows()
  else: discard

proc displayLine(value: string): string =
  var stop = min(system.len(value), 256)
  while stop < system.len(value) and (ord(value[stop]) and 192) == 128:
    dec stop
  for i in 0..<stop:
    let ch = value[i]
    result.add(if ch < ' ' or ch == '\x7F': ' ' else: ch)

proc drawRow(row, y: int; color: Color) =
  for c, x in columnX:
    mink.setDrawClip(x, y, columnWidth[c], 23)
    label(displayLine(table.cell(row, c)), x, y + 2, 1, color)
    mink.resetDrawClip()

proc draw*() =
  mink.clear(paper.r, paper.g, paper.b, 255)
  label(displayLine(heading), 40, 24, 3, ink)
  if system.len(message) > 0:
    label(message, 40, 91, 1, ink)
    return
  drawRow(0, 95, muted)
  let first = page * pageSize
  for index in first..<min(rows.len, first + pageSize):
    let y = 125 + (index - first) * 28
    if index mod 2 == 0: area((32, y, 676, 24), (232, 233, 212))
    drawRow(rows[index], y, ink)
  label(if reviewOnly: "Needs review" else: "All observations", 40, 375, 1, muted)
  label("Page " & $(page + 1) & " / " & $(lastPage() + 1), 250, 375, 1, muted)
  label("Page Up / Down   |   Space filters", 430, 375, 1, muted)
