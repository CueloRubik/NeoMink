import std/[os, strutils, unicode]
import ../platform/display
import ../project/config
from ../project/selection import locateProject, ProjectSource, missingSource, folderSource, packageSource
import ./[examples, execution, help, launcher, palette, recent, tree]
import ./editor/[document, lexer, source_files, view]

const
  width = 960
  height = 620
  sidebar = 224
  sourceTop = 134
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
    filter: string
    showHelp, showTree: bool
    tree: ProjectTree
    helpPage: int
    sidebarSize: int
    run: ProjectRun
  ActionKind = enum
    newProject, openFolder, openFile, toggleExamples, openRecent, copyExample,
    openSource, showTab, saveFile, findText, reloadFile, newSource, toggleExampleCategory, runProject, stopProject, toggleConsole,
    openHelp, changeTheme, searchCatalog, exportProject, toggleTree, toggleResources,
    showTreeItem, newFolder, renameSelection, duplicateSelection, deleteSelection,
    previousHelp, nextHelp
  Action = tuple[kind: ActionKind, index: int, label: string, x, y, w: int]

proc consoleLines(state: Workspace): seq[string] =
  let lines = state.run.output.splitLines()
  lines[max(0, lines.len - 6)..<lines.len]

proc dirty(state: Workspace): bool =
  for file in state.files:
    if file.document.dirty(): return true

proc permitClose(state: var Workspace): bool =
  if state.run.running() and state.run.exporting:
    state.error = "Wait for the export to finish before closing."
    return false
  try:
    result = not state.dirty() or confirmDiscard("Discard unsaved changes in this workspace?")
  except DisplayError as err:
    state.error = err.msg

proc area(state: Workspace): EditorArea =
  result = (state.sidebarSize + 1, sourceTop, width - state.sidebarSize - 1, editArea.height)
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
  state.tree = ProjectTree()
  state.showTree = false
  state.showHelp = false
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

proc replaceSelection(state: var Workspace) =
  let query = promptText("Find to replace", "Enter the exact text to find")
  if query.len == 0: return
  let document = addr state.files[state.active].document
  let original = document[].selection()
  if not document[].findNext(query):
    state.error = "No matching text."
    return
  let replacement = promptReplacement("Replace match", "Enter new text, or leave blank to remove the match")
  if not replacement.accepted:
    document[].select(original.anchor, original.caret)
    return
  if not document[].insert(replacement.text):
    document[].select(original.anchor, original.caret)
    state.error = "The replacement is invalid or exceeds the source file limit."
    return
  state.views[state.active].ensureCaret(document[], state.area())
  state.editing = true

proc tryOpenProject(state: var Workspace; path: string) =
  state.error = ""
  try: state.openProject(path)
  except CatchableError as err: state.error = err.msg

proc saveForExport(state: var Workspace) =
  if state.run.running() or state.project.kind == missingSource: return
  if state.dirty():
    state.error = "Save open changes before exporting the project."
    return
  let selection = choosePath(exportArchive)
  if selection.len == 0: return
  let path = absolutePath(expandTilde(selection))
  let destination = if path.splitFile.ext.len == 0: path & ".zip" else: path
  if destination.splitFile.ext.toLowerAscii() != ".zip":
    raise newException(IOError, "Use a new .zip path for the portable export.")
  state.run.beginExport(state.project.path, destination)
  state.showExamples = false
  state.showHelp = false
  state.showConsole = true
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc startProject(state: var Workspace) =
  if state.run.running() or state.project.kind == missingSource: return
  if state.dirty():
    state.error = "Save open changes before running the project."
    return
  if not confirmRun("Run this project as trusted Nim code?"): return
  state.run.beginRun(state.project.path)
  state.showHelp = false
  state.showExamples = false
  state.showConsole = true
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc actions(state: Workspace): seq[Action] =
  result = @[(newProject, 0, "New", 12, 10, 65),
              (openFolder, 0, "Open folder", 85, 10, 100),
              (openFile, 0, "Open file", 193, 10, 90),
              (toggleExamples, 0, "Examples", 291, 10, 94)]
  if not state.showTree:
    for i, label in recentLabels(state.recentPaths):
      result.add((openRecent, i, label[1..^1], 12, 186 + 34 * i, state.sidebarSize - 24))
  if state.showHelp:
    result.add((previousHelp, 0, "Previous", state.sidebarSize + 22, 418, 92))
    result.add((nextHelp, 0, "Next", state.sidebarSize + 126, 418, 92))
  elif state.showExamples:
    let lessons = state.category.examplesIn()
    var row = 0
    for i, example in lessons:
      if state.filter.len > 0 and not example.label.toLowerAscii().contains(state.filter): continue
      result.add((copyExample, i, example.label, state.sidebarSize + 24, 132 + 38 * row, 250))
      inc row
    for index, name in ["Foundations", "Shapes", "Animation", "Interfaces", "Administration"]:
      result.add((toggleExampleCategory, index, name, state.sidebarSize + 294, 173 + index * 35, 110))
    result.add((searchCatalog, 0, "Filter", state.sidebarSize + 294, 350, 110))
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
                  state.sidebarSize + 9 + index * ((width - state.sidebarSize - 16) div 8), 92, (width - state.sidebarSize - 16) div 8 - 2))
  if state.project.kind != missingSource:
    if state.run.running() and not state.run.exporting:
      result.add((stopProject, 0, "Stop", 762, 10, 54))
    elif not state.run.running():
      result.add((runProject, 0, "Run", 762, 10, 54))
      result.add((exportProject, 0, "Export", 12, 48, 68))
    if not state.showExamples and not state.showHelp:
      result.add((toggleConsole, 0, "Console", 822, 10, 66))
      if state.project.kind == folderSource:
        result.add((toggleTree, 0, if state.showTree: "Recents" else: "Files", 88, 48, 68))
        if state.showTree:
          result.add((toggleResources, 0, if state.tree.resources: "Project" else: "Assets", 164, 48, 68))
          for row in 0..<min(11, state.tree.items.len - state.tree.first):
            let index = state.tree.first + row
            let item = state.tree.items[index]
            let inset = min(8, item.depth) * 10
            result.add((showTreeItem, index, state.tree.caption(item), 12 + inset,
                        176 + 34 * row, state.sidebarSize - 24 - inset))
          result.add((newFolder, 0, "New folder", 240, 48, 86))
          if state.tree.selected.len > 0:
            result.add((renameSelection, 0, "Rename", 334, 48, 72))
            result.add((duplicateSelection, 0, "Duplicate", 414, 48, 78))
            result.add((deleteSelection, 0, "Delete", 500, 48, 62))
  result.add((changeTheme, 0, if lightEnabled: "Dark" else: "Light", 822, 48, 66))
  result.add((openHelp, 0, "Help", 895, 10, 52))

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
      state.showHelp = false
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
      state.filter = ""
    of searchCatalog:
      let value = promptText("Filter examples", "Enter part of a lesson title or a number")
      if value.len > 0: state.filter = value.toLowerAscii()
    of openHelp:
      state.suggestions.setLen(0)
      state.showHelp = not state.showHelp
      state.showExamples = false
      state.editing = not state.showHelp and state.files.len > 0
    of changeTheme:
      toggleTheme()
    of previousHelp:
      state.helpPage = max(0, state.helpPage - 1)
    of nextHelp:
      state.helpPage = min(helpSections.high, state.helpPage + 1)
    of exportProject:
      state.saveForExport()
    of toggleTree:
      state.showTree = not state.showTree
      if state.showTree: state.tree.refresh(state.root)
    of toggleResources:
      state.tree.resources = not state.tree.resources
      state.tree.first = 0
      state.tree.selected = ""
      state.tree.refresh(state.root)
    of showTreeItem:
      let item = state.tree.select(state.root, action.index)
      if not item.folder and item.path.splitFile.ext.toLowerAscii() == ".nim":
        state.selectFile(state.root / item.path)
    of newFolder:
      let folder = promptText("New folder", "Enter a new project-relative folder path")
      if folder.len > 0:
        newFolder(state.root, folder)
        state.tree.refresh(state.root)
    of renameSelection, duplicateSelection, deleteSelection:
      let selected = state.tree.selected
      if selected.len == 0: return
      if action.kind != duplicateSelection:
        if selected == "main.nim":
          raise newException(IOError, "The project entrance main.nim must stay in place.")
        for file in state.files:
          if file.relativePath == selected or file.relativePath.startsWith(selected & "/"):
            raise newException(IOError, "Close source tabs for this item before moving or deleting it.")
      case action.kind
      of renameSelection:
        let destination = promptText("Rename project item", "Enter its new project-relative path")
        if destination.len == 0: return
        renameEntry(state.root, selected, destination)
        state.tree.selected = destination
      of duplicateSelection:
        let destination = promptText("Duplicate project item", "Enter a new project-relative path")
        if destination.len == 0: return
        duplicateEntry(state.root, selected, destination)
        state.tree.selected = destination
      of deleteSelection:
        if not confirmDelete("Delete " & selected & "?"): return
        deleteEntry(state.root, selected)
        state.tree.selected = ""
      else: discard
      state.tree.refresh(state.root)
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
  let split = state.sidebarSize
  display.box(0, 0, width, 84, panel)
  display.box(0, 84, width, 1, border)
  display.box(0, 85, split, height - 115, panel)
  display.box(split, 85, 1, height - 115, border)
  display.box(split + 1, 122, width - split - 1, height - 152, palette.editor)
  display.box(0, height - 30, width, 1, border)
  display.label("NeoMink " & version, 12, height - 24, secondary)
  display.label("Project", 12, 102, secondary)
  let name = windowTitle(state.project.path.extractFilename, "No project")
  display.setClip(12, 122, split - 24, 27)
  display.label(name, 12, 125)
  display.resetClip()
  display.label(if state.showTree: (if state.tree.resources: "Assets" else: "Project files")
                else: "Recent projects", 12, 155, secondary)

  let pointer = display.pointer()
  for i, action in actions:
    let hovered = pointer.inside and pointer.x >= action.x.float and
      pointer.x < (action.x + action.w).float and pointer.y >= action.y.float and
      pointer.y < (action.y + 30).float
    let activeTab = action.kind == showTab and state.active == action.index
    let focusedAction = not state.editing and i == state.focus
    let selectedItem = action.kind == showTreeItem and state.tree.items[action.index].path == state.tree.selected
    display.box(action.x, action.y, action.w, 30, if focusedAction or activeTab or selectedItem: accent else: border)
    display.box(action.x + 1, action.y + 1, action.w - 2, 28, if hovered: palette.selection else: palette.editor)
    display.setClip(action.x + 8, action.y + 1, action.w - 16, 28)
    display.label(action.label, action.x + 8, action.y + 7)
    display.resetClip()

  if state.showHelp:
    let section = helpSections[state.helpPage]
    display.label("NeoMink help", split + 22, 98, secondary)
    display.label(section.title, split + 22, 143)
    for index, line in section.lines:
      display.label(line, split + 22, 181 + 30 * index)
  elif state.showExamples:
    let title = case state.category
      of foundationCategory: "Foundation examples"
      of shapeCategory: "Shape examples"
      of animationCategory: "Animation examples"
      of interfaceCategory: "Interface examples"
      of administrationCategory: "Administration examples"
    display.label(title, split + 16, 100)
    display.label("Copy an example into a new folder.", split + 294, 139, secondary)
  elif state.files.len > 0:
    display.render(state.views[state.active], state.files[state.active].document,
                   state.area(), state.editing, state.composition)
  elif state.project.kind == packageSource:
    display.label("Package", split + 16, 100)
    display.label("Select Run to execute this package with your approval.", split + 16, 151)
  else:
    display.label("Workspace", split + 16, 100)
    display.label("Create a project, open a folder, or browse examples.", split + 16, 151, secondary)

  if state.suggestions.len > 0:
    let menuX = split + 12
    let menuY = state.area().y + state.area().height - 126
    display.box(menuX, menuY, 220, 122, background)
    display.label("Completions", menuX + 8, menuY + 5, secondary)
    for index, name in state.suggestions:
      let y = menuY + 23 + index * 18
      if index == state.completionFocus:
        display.box(menuX + 4, y, 212, 17, palette.selection)
      display.drawCode(name, menuX + 9, y, ink)

  if state.showConsole and not state.showExamples and not state.showHelp:
    let y = editArea.y + editArea.height - 144
    display.box(split + 1, y, width - split - 1, 144, panel)
    display.box(split + 1, y, width - split - 1, 1, border)
    let status = if state.run.stopping: "Stopping"
                 elif state.run.running(): (if state.run.exporting: "Exporting" else: "Running")
                 elif state.run.status >= 0: "Exited with status " & $state.run.status
                 else: "Ready"
    display.label("Console  |  " & status, split + 12, y + 8, secondary)
    display.setClip(split + 8, y + 30, width - split - 16, 109)
    for index, line in state.consoleLines():
      if line.len == 0: continue
      let output = if validateUtf8(line) == -1: line.runeSubStr(0, 170) else: "[non-UTF-8 output]"
      display.drawCode(windowTitle(output, " "), split + 12, y + 31 + 17 * index, if ".nim(" in line: accent else: ink)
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
    let message = if state.showTree and state.tree.resources and state.tree.selected.len > 0:
                    state.tree.selected else: status
    display.label(message, 176, height - 24, secondary)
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
  state.files.len > 0 and not state.showExamples and not state.showHelp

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
  of "h": state.replaceSelection()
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
  restoreTheme()
  var state = Workspace(recentPaths: readRecent(), run: ProjectRun(status: -1), sidebarSize: sidebar)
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
  var resizing = false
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
        if state.showHelp:
          state.showHelp = false
        elif shift and state.run.running():
          state.run.stop()
        elif state.showExamples:
          state.showExamples = false
          state.focus = 3
        elif state.editing:
          state.editing = false
        elif state.permitClose(): return 0
        break
      of "f1":
        state.activate((openHelp, 0, "", 0, 0, 0))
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
      if pointer.inside and pointer.y >= 85 and
          display.mouseButton(mouseBegan, 0) and abs(pointer.x - state.sidebarSize.float) < 7:
        resizing = true
      if resizing:
        if display.mouseButton(mouseHeld, 0) and pointer.inside:
          state.sidebarSize = clamp(int(pointer.x), 166, 288)
        else:
          resizing = false
      if pointer.inside and state.showTree and pointer.x < state.sidebarSize.float:
        state.tree.first = clamp(state.tree.first - int(display.wheelY()), 0,
                                 max(0, state.tree.items.len - 11))
      let editorBounds = state.area()
      let inEditor = pointer.inside and pointer.x >= editorBounds.x.float and
        pointer.y >= editorBounds.y.float and pointer.y < (editorBounds.y + editorBounds.height).float
      if state.hasEditor() and inEditor and not resizing:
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
        if state.showConsole and not state.showExamples and not state.showHelp and state.project.kind == folderSource and
            pointer.inside and pointer.x > state.sidebarSize.float and pointer.y >= firstConsoleLine.float and not selecting:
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
