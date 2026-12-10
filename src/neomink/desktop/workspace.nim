import std/[os, strutils, unicode]
import ../platform/display
import ../project/config
from ../project/selection import locateProject, ProjectSource, missingSource, folderSource, packageSource
import ./[examples, execution, launcher, palette, recent]
import ./editor/[document, lexer, source_files, view]

const
  width = 960
  height = 620
  sidebar = 224
  sourceTop = 96
  editArea: EditorArea = (sidebar + 1, sourceTop, width - sidebar - 1, height - sourceTop - 31)

type
  Workspace = object
    project: ProjectSource
    recentPaths: seq[string]
    files: seq[EditorFile]
    views: seq[EditorView]
    active, focus: int
    root, composition: string
    suggestions: seq[string]
    completionStart, completionFocus: int
    editing: bool
    error: string
    showExamples, showConsole: bool
    category: ExampleCategory
    run: ProjectRun
  ActionKind = enum
    newProject, openFolder, openFile, toggleExamples, openRecent, copyExample,
    openSource, showTab, saveFile, findText, reloadFile, newSource, toggleExampleCategory, runProject, stopProject, toggleConsole
  Action = tuple[kind: ActionKind, index: int, label: string, x, y, w: int]

proc consoleLines(state: Workspace): seq[string] =
  let lines = state.run.output.splitLines()
  lines[max(0, lines.len - 6)..<lines.len]

proc dirty(state: Workspace): bool =
  for file in state.files:
    if file.document.dirty(): return true

proc permitClose(state: var Workspace): bool =
  try:
    result = not state.dirty() or confirmDiscard("Discard unsaved changes in this workspace?")
  except DisplayError as err:
    state.error = err.msg

proc area(state: Workspace): EditorArea =
  result = editArea
  if state.showConsole: result.height -= 144

proc openProject(state: var Workspace; path: string) =
  let project = locateProject(path)
  if project.kind == missingSource:
    raise newException(IOError, "Choose a folder containing main.nim, main.nim itself, or a .mink package.")
  if project == state.project:
    state.showExamples = false
    return
  if state.run.running():
    raise newException(IOError, "Stop the current project before opening another.")
  var root = ""
  var files: seq[EditorFile]
  if project.kind == folderSource:
    root = expandFilename(project.path)
    files.add(loadSource(root, "main.nim"))
  if not state.permitClose(): return
  state.project = project
  state.root = root
  state.files = files
  state.views.setLen(files.len)
  if state.views.len > 0: state.views[0] = EditorView()
  state.active = 0
  state.composition = ""
  state.editing = files.len > 0
  state.showExamples = false
  rememberRecent(project.path)
  state.recentPaths = readRecent()

proc selectFile(state: var Workspace; path: string) =
  let absolute = absolutePath(expandTilde(path)).normalizedPath()
  let relative = relativePath(absolute, state.root)
  for index, file in state.files:
    if file.relativePath == relative:
      state.active = index
      state.editing = true
      return
  if state.files.len == 8:
    raise newException(IOError, "Close a tab before opening another source file.")
  state.files.add(loadSource(state.root, relative))
  state.views.add(EditorView())
  state.active = state.files.high
  state.editing = true

proc openDiagnostic(state: var Workspace; output: string) =
  let left = output.rfind(".nim(")
  if left < 0: return
  let right = output.find(')', left + 5)
  if right < 0: return
  let pieces = output[left + 5..<right].split(',')
  if pieces.len != 2: return
  let reported = output[0..left + 3].strip()
  let path = if reported.len >= 5 and reported[0..3] == "NF04": reported[5..^1] else: reported
  let line = parseInt(pieces[0].strip()) - 1
  let column = parseInt(pieces[1].strip()) - 1
  if line < 0 or column < 0: return
  state.selectFile(if path.isAbsolute: path else: state.root / path)
  let document = addr state.files[state.active].document
  if line >= document[].lineCount(): return
  var position = document[].lineStart(line)
  for _ in 0..<column:
    if position == document[].lineEnd(line): break
    position = document[].nextPosition(position)
  document[].moveCaret(position)
  state.views[state.active].ensureCaret(document[], state.area())

proc findSelection(state: var Workspace) =
  let query = promptText("Find in file", "Enter the exact text to find")
  if query.len == 0: return
  if state.files[state.active].document.findNext(query):
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())
    state.editing = true
  else:
    state.error = "No matching text."

proc tryOpenProject(state: var Workspace; path: string) =
  state.error = ""
  try: state.openProject(path)
  except CatchableError as err: state.error = err.msg

proc startProject(state: var Workspace) =
  if state.run.running() or state.project.kind == missingSource: return
  if state.dirty():
    state.error = "Save open changes before running the project."
    return
  if not confirmRun("Run this project as trusted Nim code?"): return
  state.run.beginRun(state.project.path)
  state.showExamples = false
  state.showConsole = true
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc actions(state: Workspace): seq[Action] =
  result = @[(newProject, 0, "New", 12, 10, 65),
              (openFolder, 0, "Open folder", 85, 10, 100),
              (openFile, 0, "Open file", 193, 10, 90),
              (toggleExamples, 0, "Examples", 291, 10, 94)]
  for i, label in recentLabels(state.recentPaths):
    result.add((openRecent, i, label[1..^1], 12, 154 + 34 * i, 200))
  if state.showExamples:
    let lessons = state.category.examplesIn()
    for i, example in lessons:
      result.add((copyExample, i, example.label, sidebar + 24, 100 + 38 * i, 260))
    for index, name in ["Foundations", "Shapes", "Animation"]:
      result.add((toggleExampleCategory, index, name, sidebar + 300, 136 + index * 35, 110))
  elif state.project.kind == folderSource:
    result.add((openSource, 0, "Open source", 402, 10, 107))
    result.add((newSource, 0, "New source", 513, 10, 85))
    if state.files.len > 0:
      result.add((saveFile, 0, "Save", 602, 10, 44))
      result.add((findText, 0, "Find", 650, 10, 44))
      result.add((reloadFile, 0, "Reload", 698, 10, 58))
    for index, file in state.files:
      let marker = if file.document.dirty(): "* " else: ""
      result.add((showTab, index, marker & windowTitle(file.relativePath),
                  sidebar + 9 + index * 89, 54, 87))
  if state.project.kind != missingSource:
    if state.run.running():
      result.add((stopProject, 0, "Stop", 762, 10, 54))
    else:
      result.add((runProject, 0, "Run", 762, 10, 54))
    if not state.showExamples:
      result.add((toggleConsole, 0, "Console", 822, 10, 66))

proc reloadSource(state: var Workspace) =
  let tab = addr state.files[state.active]
  let fresh = loadSource(state.root, tab[].relativePath)
  if tab[].document.dirty() and not confirmDiscard("Discard unsaved changes and reload this file?"):
    return
  tab[] = fresh
  state.views[state.active] = EditorView()
  state.composition = ""

proc activate(state: var Workspace; action: Action) =
  state.error = ""
  try:
    case action.kind
    of toggleExamples:
      state.showExamples = not state.showExamples
      state.editing = not state.showExamples and state.files.len > 0
      return
    of newProject:
      let path = newProjectDialog()
      if path.len > 0: state.openProject(path)
    of openFolder, openFile:
      let folder = action.kind == openFolder
      let path = choosePath(if folder: projectDirectory else: projectFile)
      if path.len == 0: return
      let expanded = expandTilde(path)
      if (folder and not dirExists(expanded)) or (not folder and not fileExists(expanded)):
        raise newException(IOError, "The selected path does not match the file or folder picker.")
      state.openProject(expanded)
    of openRecent:
      state.openProject(state.recentPaths[action.index])
    of copyExample:
      let path = promptText("Copy example", "Enter the path to a new folder for the example")
      if path.len > 0: state.openProject(createExampleCopy(action.index, path, state.category))
    of toggleExampleCategory:
      state.category = ExampleCategory(action.index)
    of openSource:
      let path = choosePath(nimSourceFile)
      if path.len > 0: state.selectFile(path)
    of newSource:
      if state.files.len == 8:
        raise newException(IOError, "Close a tab before adding another source file.")
      let path = promptText("New Nim source", "Enter a new project-relative .nim file")
      if path.len > 0:
        state.files.add(createSource(state.root, path))
        state.views.add(EditorView())
        state.active = state.files.high
        state.editing = true
    of showTab:
      state.active = action.index
      state.editing = true
      state.composition = ""
    of saveFile:
      state.files[state.active].writeSource(state.root)
    of reloadFile:
      state.reloadSource()
    of runProject:
      state.startProject()
    of stopProject:
      state.run.stop()
    of toggleConsole:
      state.showConsole = not state.showConsole
      if state.files.len > 0:
        state.views[state.active].ensureCaret(state.files[state.active].document, state.area())
    of findText:
      state.findSelection()
  except CatchableError as err:
    state.error = err.msg
  state.focus = min(state.focus, state.actions().high)

proc box(display: ptr Display; x, y, w, h: int; color: Rgba) =
  display.fill([x.cfloat, y.cfloat, w.cfloat, h.cfloat], color)

proc label(display: ptr Display; text: string; x, y: int; color = ink) =
  display.drawText(text, x.float, y.float, 1, color)

proc render(display: ptr Display; state: Workspace; actions: seq[Action]; version: string) =
  display.clear(background)
  display.box(0, 0, width, 48, panel)
  display.box(0, 48, width, 1, border)
  display.box(0, 49, sidebar, height - 79, panel)
  display.box(sidebar, 49, 1, height - 79, border)
  display.box(sidebar + 1, 83, width - sidebar - 1, height - 113, palette.editor)
  display.box(0, height - 30, width, 1, border)
  display.label("NeoMink " & version, 12, height - 24, secondary)
  display.label("Project", 12, 64, secondary)
  let name = windowTitle(state.project.path.extractFilename, "No project")
  display.setClip(12, 84, sidebar - 24, 30)
  display.label(name, 12, 87)
  display.resetClip()
  display.label("Recent projects", 12, 129, secondary)

  let pointer = display.pointer()
  for i, action in actions:
    let hovered = pointer.inside and pointer.x >= action.x.float and
      pointer.x < (action.x + action.w).float and pointer.y >= action.y.float and
      pointer.y < (action.y + 30).float
    let activeTab = action.kind == showTab and state.active == action.index
    let focusedAction = not state.editing and i == state.focus
    display.box(action.x, action.y, action.w, 30, if focusedAction or activeTab: accent else: border)
    display.box(action.x + 1, action.y + 1, action.w - 2, 28, if hovered: palette.selection else: palette.editor)
    display.setClip(action.x + 8, action.y + 1, action.w - 16, 28)
    display.label(action.label, action.x + 8, action.y + 7)
    display.resetClip()

  if state.showExamples:
    let title = case state.category
      of foundationCategory: "Foundation examples"
      of shapeCategory: "Shape examples"
      of animationCategory: "Animation examples"
    display.label(title, sidebar + 16, 58)
    display.label("Select an example to copy into a new folder.", sidebar + 300, 106, secondary)
  elif state.files.len > 0:
    display.render(state.views[state.active], state.files[state.active].document,
                   state.area(), state.editing, state.composition)
  elif state.project.kind == packageSource:
    display.label("Package", sidebar + 16, 58)
    display.label("Select Run to execute this package with your approval.", sidebar + 16, 110)
  else:
    display.label("Workspace", sidebar + 16, 58)
    display.label("Create a project, open a folder, or browse examples.", sidebar + 16, 110, secondary)

  if state.suggestions.len > 0:
    let menuX = sidebar + 12
    let menuY = state.area().y + state.area().height - 126
    display.box(menuX, menuY, 220, 122, background)
    display.label("Completions", menuX + 8, menuY + 5, secondary)
    for index, name in state.suggestions:
      let y = menuY + 23 + index * 18
      if index == state.completionFocus:
        display.box(menuX + 4, y, 212, 17, palette.selection)
      display.drawCode(name, menuX + 9, y, ink)

  if state.showConsole and not state.showExamples:
    let y = editArea.y + editArea.height - 144
    display.box(sidebar + 1, y, width - sidebar - 1, 144, panel)
    display.box(sidebar + 1, y, width - sidebar - 1, 1, border)
    let status = if state.run.stopping: "Stopping"
                 elif state.run.running(): "Running"
                 elif state.run.status >= 0: "Exited with status " & $state.run.status
                 else: "Ready"
    display.label("Console  |  " & status, sidebar + 12, y + 8, secondary)
    display.setClip(sidebar + 8, y + 30, width - sidebar - 16, 109)
    for index, line in state.consoleLines():
      if line.len == 0: continue
      let output = if validateUtf8(line) == -1: line.runeSubStr(0, 170) else: "[non-UTF-8 output]"
      display.drawCode(windowTitle(output, " "), sidebar + 12, y + 31 + 17 * index, if ".nim(" in line: accent else: ink)
    display.resetClip()

  display.setClip(176, height - 29, width - 188, 28)
  if state.error.len > 0:
    display.label(windowTitle(state.error), 176, height - 24, errorInk)
  else:
    let status = case state.project.kind
      of missingSource: "Ready"
      of folderSource:
        if state.files.len == 0: "No source file open"
        else:
          let file = state.files[state.active]
          let caret = file.document.selection().caret
          let line = file.document.positionLine(caret)
          let column = runeLen(file.document.text()[file.document.lineStart(line)..<caret]) + 1
          file.relativePath & "  |  Line " & $(line + 1) & ", column " & $column &
            (if file.document.dirty(): "  |  Unsaved" else: "")
      of packageSource: "Package selected"
    display.label(status, 176, height - 24, secondary)
  display.resetClip()
  display.present()

proc closeTab(state: var Workspace) =
  if state.files[state.active].document.dirty() and
      not confirmDiscard("Discard unsaved changes in this file?"): return
  state.files.delete(state.active)
  state.views.delete(state.active)
  state.active = max(0, min(state.active, state.files.high))
  state.focus = min(state.focus, state.actions().high)
  state.editing = state.files.len > 0
  state.composition = ""

proc hasEditor(state: Workspace): bool =
  state.files.len > 0 and not state.showExamples

proc requestCompletion(state: var Workspace) =
  let document = state.files[state.active].document
  let caret = document.selection().caret
  let line = document.positionLine(caret)
  let start = document.lineStart(line)
  let matches = completions(document.lineText(line), caret - start)
  state.completionStart = start + matches.first
  state.suggestions = matches.names[0..<min(5, matches.names.len)]
  state.completionFocus = 0

proc acceptCompletion(state: var Workspace) =
  let document = addr state.files[state.active].document
  document[].select(state.completionStart, document[].selection().caret)
  discard document[].insert(state.suggestions[state.completionFocus])
  state.suggestions.setLen(0)
  state.views[state.active].ensureCaret(document[], state.area())

proc editorShortcut(state: var Workspace; key: string; shift: bool): bool =
  if key == "enter":
    state.startProject()
    return true
  if not state.hasEditor(): return false
  case key
  of "space":
    if not state.editing: return false
    state.requestCompletion()
  of "s":
    if shift:
      for file in state.files.mitems: file.writeSource(state.root)
    else: state.files[state.active].writeSource(state.root)
  of "f": state.findSelection()
  of "w": state.closeTab()
  of "r": state.reloadSource()
  of "home", "end":
    if not state.editing: return false
    let document = addr state.files[state.active].document
    let position = if key == "home": 0 else: document[].text().len
    document[].moveCaret(position, shift)
  of "a":
    if not state.editing: return false
    let document = addr state.files[state.active].document
    document[].select(0, document[].text().len)
  of "c", "x":
    if not state.editing: return false
    let document = addr state.files[state.active].document
    let selected = document[].selectedText()
    if selected.len > 0 and selected.len <= documentLimit and setClipboardText(selected) and key == "x":
      discard document[].insert("")
  of "v":
    if not state.editing: return false
    let clipboard = clipboardText(documentLimit)
    if clipboard.len > 0 and not state.files[state.active].document.insert(clipboard):
      state.error = "The pasted text is invalid or exceeds the source file limit."
  of "z", "y":
    if not state.editing: return false
    if key == "y" or shift: state.files[state.active].document.redo()
    else: state.files[state.active].document.undo()
  else: return false
  if state.hasEditor():
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())
  true

proc editorKey(state: var Workspace; key: string; shift: bool) =
  let document = addr state.files[state.active].document
  case key
  of "enter": discard document[].insert("\n")
  of "tab": discard document[].insert("\t")
  of "backspace", "delete": document[].erase(key == "backspace")
  of "left", "right", "up", "down", "pageup", "pagedown", "home", "end":
    document[].reposition(key, shift, state.area().height div rowHeight)
  else: return
  state.views[state.active].ensureCaret(document[], state.area())

proc workspaceHome*(version, icon: string; initial = ""): int =
  var state = Workspace(recentPaths: readRecent(), run: ProjectRun(status: -1))
  if initial.len > 0: state.tryOpenProject(initial)
  let display = openDisplay("NeoMink", width, height, true)
  defer: display.close()
  defer: state.run.finish()
  display.enableProjectDrop()
  if icon.len > 0: display.setWindowIcon(icon.cstring)
  display.setTextInput(state.editing)
  display.render(state, state.actions(), version)
  var selecting = false
  var clickAnchor = 0
  while true:
    let actions = state.actions()
    display.beginInput()
    var chosen = -1
    var dropped = ""
    var redraw = state.run.poll()
    while true:
      let (kind, key) = display.nextEvent()
      if kind == none: break
      redraw = true
      if kind == closing:
        if state.permitClose(): return 0
        break
      if kind == droppedFile:
        dropped = key
        break
      if kind == blurred:
        selecting = false
        state.composition = ""
      if state.hasEditor() and state.editing:
        if kind == editingText:
          state.composition = if key.len <= 320 and validateUtf8(key) == -1: key else: ""
        if kind == enteredText:
          state.composition = ""
          state.suggestions.setLen(0)
          if not state.files[state.active].document.insert(key):
            state.error = "The text is invalid or exceeds the source file limit."
          else:
            state.error = ""
            state.views[state.active].ensureCaret(state.files[state.active].document, state.area())
      if kind notin {pressed, repeated}: continue
      let mods = display.modifiers()
      let shift = (mods and 1) != 0
      let control = (mods and 2) != 0
      if state.suggestions.len > 0 and not control:
        case key
        of "down", "up":
          let offset = if key == "down": 1 else: state.suggestions.len - 1
          state.completionFocus = (state.completionFocus + offset) mod state.suggestions.len
          continue
        of "enter", "tab":
          state.acceptCompletion()
          continue
        of "escape":
          state.suggestions.setLen(0)
          continue
        else:
          state.suggestions.setLen(0)
      if control:
        state.error = ""
        if kind == pressed:
          try:
            if state.editorShortcut(key, shift): break
          except CatchableError as err:
            state.error = err.msg
            break
        case key
        of "n": chosen = 0
        of "o": chosen = 1
        else: discard
        if chosen >= 0: break
        continue
      case key
      of "escape":
        if shift and state.run.running():
          state.run.stop()
        elif state.showExamples:
          state.showExamples = false
          state.focus = 3
        elif state.editing:
          state.editing = false
        elif state.permitClose(): return 0
        break
      of "f6":
        state.editing = not state.editing and state.hasEditor()
        break
      else: discard
      if state.hasEditor() and state.editing:
        state.editorKey(key, shift)
      elif key == "tab" and kind == pressed:
        let step = if shift: actions.len - 1 else: 1
        state.focus = (state.focus + step) mod actions.len
      elif key in ["enter", "space"] and kind == pressed:
        chosen = state.focus
        break
    if dropped.len > 0:
      state.suggestions.setLen(0)
      if state.project.kind == folderSource and dropped.splitFile.ext == ".nim" and
          dropped.extractFilename != "main.nim":
        try: state.selectFile(dropped)
        except CatchableError as err: state.error = err.msg
      else:
        state.tryOpenProject(dropped)
      state.focus = 0
      selecting = false
    else:
      let pointer = display.pointer()
      let editorBounds = state.area()
      let inEditor = pointer.inside and pointer.x >= editorBounds.x.float and
        pointer.y >= editorBounds.y.float and pointer.y < (editorBounds.y + editorBounds.height).float
      if state.hasEditor() and inEditor:
        let document = addr state.files[state.active].document
        let view = addr state.views[state.active]
        if display.mouseButton(mouseBegan, 0):
          state.suggestions.setLen(0)
          state.editing = true
          selecting = true
          let position = view[].positionAt(document[], editorBounds, pointer.x, pointer.y)
          clickAnchor = if (display.modifiers() and 1) != 0: document[].selection().anchor else: position
          document[].select(clickAnchor, position)
        elif redraw and selecting:
          let position = view[].positionAt(document[], editorBounds, pointer.x, pointer.y)
          document[].select(clickAnchor, position)
        view[].top = clamp(view[].top - int(display.wheelY() * 3), 0,
                          max(0, document[].lineCount() - state.area().height div rowHeight))
      if display.mouseButton(mouseEnded, 0):
        let firstConsoleLine = editArea.y + editArea.height - 144 + 31
        if state.showConsole and not state.showExamples and state.project.kind == folderSource and
            pointer.inside and pointer.x > sidebar.float and pointer.y >= firstConsoleLine.float and not selecting:
          let consoleRow = (int(pointer.y) - firstConsoleLine) div 17
          let lines = state.consoleLines()
          if consoleRow < lines.len:
            try: state.openDiagnostic(lines[consoleRow])
            except CatchableError as err: state.error = err.msg
        if pointer.inside and not selecting:
          for i, action in actions:
            if pointer.x >= action.x.float and pointer.x < (action.x + action.w).float and
               pointer.y >= action.y.float and pointer.y < (action.y + 30).float:
              chosen = i
              break
        selecting = false
      if chosen >= 0:
        state.suggestions.setLen(0)
        state.focus = chosen
        state.activate(actions[chosen])
    if redraw:
      display.setTextInput(state.editing)
      display.render(state, state.actions(), version)
    sleep(16)
