import mink, mink_ui

type
  QueueItem = object
    title: string
    complete: bool
  View = enum queueView, completedView
  FileAction = enum noAction, importQueue, exportQueue

const
  background: Color = (22, 28, 33)
  panel: Color = (35, 44, 49)
  text: Color = (240, 243, 239)
  muted: Color = (174, 191, 183)
  accent: Color = (166, 224, 183)
  visibleRows = 8
  maxItems = 120
  titleBox: Bounds = (40, 109, 526, 42)
  addBox: Bounds = (580, 109, 140, 42)
  switchBox: Bounds = (40, 490, 190, 42)
  importBox: Bounds = (466, 490, 112, 42)
  exportBox: Bounds = (594, 490, 126, 42)

var
  items: seq[QueueItem]
  visible: seq[int]
  view: View
  selected, first: int
  titleField: TextField
  addButton, switchButton, importButton, exportButton: Button
  editing: bool
  fileAction: FileAction
  message: string

proc configure*() =
  mink.setTitle("Work Queue")
  mink.setApplicationId("work-queue")
  mink.setPersistentState(true)
  mink.setWindowSize(760, 590)
  mink.setResizable(true)

proc validTitle(title: string): bool =
  if system.len(title) notin 1..256: return false
  var hasText = false
  for ch in title:
    if ch < ' ' or ch == '\x7f': return false
    if ch != ' ': hasText = true
  hasText

proc rebuildRows() =
  visible.setLen(0)
  for index, item in items:
    if item.complete == (view == completedView): visible.add(index)
  selected = clamp(selected, 0, max(0, visible.high))
  first = clamp(first, 0, max(0, visible.len - visibleRows))
  if selected < first: first = selected
  if selected >= first + visibleRows: first = selected - visibleRows + 1

proc saveQueue() =
  var state = ""
  for item in items:
    state.add(if item.complete: "1\t" else: "0\t")
    state.add(item.title & "\n")
  mink.saveState(state)

proc focusTitle(active: bool) =
  editing = active
  titleField.endInteraction()
  mink.setTextInput(active)
  if active: titleField.syncInputArea()

proc load*() =
  for line in splitTextLines(mink.loadState()):
    if items.len == maxItems: break
    if system.len(line) > 2 and line[0] in {'0', '1'} and line[1] == '\t' and validTitle(line[2..<system.len(line)]):
      items.add(QueueItem(title: line[2..<system.len(line)], complete: line[0] == '1'))
  titleField = initTextField(titleBox, "", limit = 256)
  addButton = initButton(addBox, "Add item")
  switchButton = initButton(switchBox, "Completed items")
  importButton = initButton(importBox, "Import")
  exportButton = initButton(exportBox, "Export")
  rebuildRows()
  focusTitle(true)

proc addItem() =
  let title = titleField.text()
  if not validTitle(title):
    message = "Enter an item title."
    return
  if items.len == maxItems:
    message = "The queue is full."
    return
  items.add(QueueItem(title: title))
  titleField = initTextField(titleBox, "", limit = 256)
  saveQueue()
  view = queueView
  selected = items.high
  switchButton = initButton(switchBox, "Completed items")
  rebuildRows()
  focusTitle(true)
  message = "Item added."

proc changeView() =
  view = if view == queueView: completedView else: queueView
  switchButton = initButton(switchBox, if view == queueView: "Completed items" else: "Open items")
  selected = 0
  rebuildRows()
  focusTitle(false)

proc toggleItem() =
  if visible.len == 0: return
  let index = visible[selected]
  items[index].complete = not items[index].complete
  saveQueue()
  rebuildRows()
  message = if view == queueView: "Item completed." else: "Item reopened."

proc textEntered*(value: string) =
  if editing:
    discard titleField.insert(value)
    titleField.syncInputArea()

proc textEditing*(value: string) =
  if editing: titleField.preview(value)

proc keyPressed*(key: string) =
  if editing and titleField.composing(): return
  let control = mink.modifierDown("ctrl")
  if control and key == "o": fileAction = importQueue
  elif control and key == "s": fileAction = exportQueue
  elif key == "escape": mink.quit()
  elif key == "tab": focusTitle(not editing)
  elif editing:
    if key == "enter": addItem()
    elif titleField.editKey(key, shift = mink.modifierDown("shift"), control = control):
      titleField.syncInputArea()
  else:
    case key
    of "left", "right": changeView()
    of "up": dec selected
    of "down": inc selected
    of "enter", "space": toggleItem()
    else: discard
    rebuildRows()

proc importItems() =
  let picked = mink.openTextDialog()
  case picked.status
  of textOpened:
    var added = 0
    for line in splitTextLines(picked.text):
      if items.len >= maxItems: break
      if validTitle(line):
        items.add(QueueItem(title: line))
        inc added
    if added != 0:
      saveQueue()
      rebuildRows()
    message = "Imported " & $added & " items."
  of textCancelled: discard
  of textUnavailable: message = "Could not open that text file."

proc exportItems() =
  var report = ""
  for item in items:
    report.add(if item.complete: "[x] " else: "[ ] ")
    report.add(item.title & "\n")
  case mink.saveTextDialog(report)
  of textSaved: message = "Report exported."
  of textSaveCancelled: discard
  of textSaveUnavailable: message = "Could not export the report."
  of textDestinationExists: message = "Choose a new filename."

proc update*(dt: float) =
  if mink.mousePressed("left"):
    let x = mink.mouseX()
    let y = mink.mouseY()
    if titleBox.contains(x, y): focusTitle(true)
    elif addBox.contains(x, y): addItem()
    elif switchBox.contains(x, y): changeView()
    elif importBox.contains(x, y): fileAction = importQueue
    elif exportBox.contains(x, y): fileAction = exportQueue
    elif x >= 40 and x < 720 and y >= 185 and y < 465:
      let row = first + int(y - 185) div 35
      if row < visible.len:
        selected = row
        focusTitle(false)
        toggleItem()
  case fileAction
  of noAction: discard
  of importQueue: importItems()
  of exportQueue: exportItems()
  fileAction = noAction

proc draw*() =
  mink.clear(background.r, background.g, background.b, 255)
  label("Work Queue", 40, 26, 3, text)
  label(if view == queueView: "OPEN ITEMS" else: "COMPLETED ITEMS", 40, 76, 1, accent)
  drawField(titleField, editing)
  drawButton(addButton, primary = true)
  for row in 0..<min(visibleRows, visible.len - first):
    let index = first + row
    let y = 185 + row * 35
    area((40, y, 680, 32), if selected == index and not editing: (57, 69, 74) else: panel)
    mink.setDrawClip(52, y, 654, 32)
    label(items[visible[index]].title, 52, y + 8, 1, text)
    mink.resetDrawClip()
  if visible.len == 0:
    label("No items in this view.", 44, 192, 1, muted)
  drawButton(switchButton)
  drawButton(importButton)
  drawButton(exportButton)
  label(message, 40, 552, 1, muted)
