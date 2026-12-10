import std/[os, strutils, unicode]
import ../platform/display
import ../project/config
from ../project/selection import locateProject, ProjectSource, missingSource, folderSource, packageSource
import ./[execution, help, icons, launcher, library, palette, recent, tree]
import ./editor/[document, lexer, source_files, resources, view]

const
  width = 960
  height = 620
  sidebar = 224
  sourceTop = 113
  consoleHeight = 172
  consoleRows = 6
  consoleRowHeight = 17
  editArea: EditorArea = (sidebar + 1, sourceTop, width - sidebar - 1, height - sourceTop - 31)

type
  BottomPane = enum consolePane, terminalPane, problemsPane
  Workspace = object
    project: ProjectSource
    recentPaths: seq[string]
    files: seq[EditorFile]
    views: seq[EditorView]
    active, focus: int
    root, composition: string
    previewPath: string
    previewBinary: bool
    activePreview, previewPlaying: bool
    previewRevision: int
    suggestions: seq[string]
    completionStart, completionFocus: int
    editing: bool
    error: string
    showConsole: bool
    menu, menuFocus: int
    pane: BottomPane
    terminalTask: bool
    consoleOutput, terminalOutput: string
    showHelp, showTree: bool
    tree: ProjectTree
    helpPage: int
    sidebarSize: int
    run: ProjectRun
    command: Document
    commandFocused: bool
    consoleOffset: int
    commandHistory: seq[string]
    historyIndex: int
  ActionKind = enum
    newProject, openFolder, openFile, toggleExamples, openRecent,
    openSource, showTab, saveFile, findText, reloadFile, newSource, runProject, stopProject, toggleConsole,
    openHelp, openMenu, changeTheme, changeHighlight, changeFont, selectPane, shortcut, exportProject, toggleTree, toggleResources,
    showTreeItem, newFolder, renameSelection, duplicateSelection, deleteSelection,
    previousHelp, nextHelp, returnHome, closeSourceTab, focusCommand, validateProject, buildProject, showPreview, closePreview, editPreviewSource, quickOpen, playPreview, refreshPreview
  Action = tuple[kind: ActionKind, index: int, label: string, x, y, w: int]

proc paneLines(state: Workspace): seq[string] =
  let output = if state.pane == terminalPane:
                 (if state.terminalTask: state.run.output else: state.terminalOutput)
               else:
                 (if state.terminalTask: state.consoleOutput else: state.run.output)
  for line in output.splitLines():
    if state.pane != problemsPane or ".nim(" in line: result.add(line)

proc consoleLines(state: Workspace): seq[string] =
  let lines = state.paneLines()
  let last = max(0, lines.len - state.consoleOffset)
  lines[max(0, last - consoleRows)..<last]

proc dirty(state: Workspace): bool =
  for file in state.files:
    if file.document.dirty(): return true

proc permitClose(state: var Workspace): bool =
  if state.run.running() and state.run.exporting:
    state.error = "Wait for packaging to finish before closing."
    return false
  try:
    result = not state.dirty() or confirmDiscard("Discard unsaved changes in this workspace?")
  except DisplayError as err:
    state.error = err.msg

proc area(state: Workspace): EditorArea =
  result = (state.sidebarSize + 1, sourceTop, width - state.sidebarSize - 1, editArea.height)
  if state.showConsole: result.height -= consoleHeight

proc openProject(state: var Workspace; path: string) =
  let project = locateProject(absolutePath(expandTilde(path)))
  if project.kind == missingSource:
    raise newException(IOError, "Choose a folder containing main.nim, main.nim itself, or a .mink package.")
  if project == state.project:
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
  state.previewPath = ""
  state.activePreview = false
  state.tree = ProjectTree()
  state.showTree = files.len > 0
  if state.showTree: state.tree.refresh(root)
  state.showHelp = false
  state.files = files
  state.views.setLen(files.len)
  if state.views.len > 0: state.views[0] = EditorView()
  state.active = 0
  state.composition = ""
  state.editing = files.len > 0
  state.showConsole = false
  state.commandFocused = false
  state.consoleOffset = 0
  state.run = ProjectRun(status: -1)
  state.command = initDocument("")
  state.consoleOutput = ""
  state.terminalOutput = ""
  state.terminalTask = false
  state.pane = consolePane
  state.commandHistory.setLen(0)
  state.historyIndex = 0
  rememberRecent(project.path)
  state.recentPaths = readRecent()

proc selectFile(state: var Workspace; path: string; textOnly = false) =
  let absolute = absolutePath(expandTilde(path)).normalizedPath()
  let relative = relativePath(absolute, state.root)
  if not textOnly and resourceKind(relative) != textFile:
    state.previewPath = relative
    state.previewBinary = false
    state.activePreview = true
    state.editing = false
    return
  for index, file in state.files:
    if file.relativePath == relative:
      state.active = index
      state.activePreview = false
      state.editing = true
      return
  if state.files.len == 8:
    raise newException(IOError, "Close a tab before opening another source file.")
  try: state.files.add(loadSource(state.root, relative))
  except ValueError:
    if textOnly or relative.splitFile.ext.toLowerAscii == ".nim": raise
    state.previewPath = relative
    state.previewBinary = true
    state.activePreview = true
    state.editing = false
    return
  except IOError:
    if textOnly or relative.splitFile.ext.toLowerAscii == ".nim": raise
    # A long file can still be inspected as a bounded byte prefix.
    discard readProjectFile(state.root, relative, 1, prefix = true)
    state.previewPath = relative
    state.previewBinary = true
    state.activePreview = true
    state.editing = false
    return
  state.activePreview = false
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
  state.selectFile((if path.isAbsolute: path else: state.root / path), textOnly = true)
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

proc attachTask(state: var Workspace; previous: string; terminal: bool) =
  if state.terminalTask: state.terminalOutput = previous
  else: state.consoleOutput = previous
  state.terminalTask = terminal
  state.pane = if terminal: terminalPane else: consolePane
  state.showConsole = true
  state.consoleOffset = 0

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
  let previous = state.run.output
  state.run.beginExport(state.project.path, destination)
  state.showHelp = false
  state.attachTask(previous, false)
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc startBuild(state: var Workspace) =
  if state.run.running() or state.project.kind == missingSource: return
  if state.dirty():
    state.error = "Save open changes before building the project."
    return
  let selection = promptText("Build application", "Enter a new folder, .zip, or .deb path")
  if selection.len == 0: return
  let destination = absolutePath(expandTilde(selection),
    if state.root.len > 0: state.root.parentDir else: state.project.path.parentDir)
  let id = promptReplacement("Application ID",
    "Use lowercase letters, digits, and hyphens. Leave blank to keep the project ID.")
  if not id.accepted: return
  var args = @["build", state.project.path, "-o", destination]
  if id.text.len > 0:
    validateProjectId(id.text, "Invalid application ID. Use lowercase letters, digits, and hyphens.")
    args.add(["--id", id.text])
  let previous = state.run.output
  state.run.beginCommand(args, "", "mink " & quoteShellCommand(args))
  state.attachTask(previous, false)
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc startProject(state: var Workspace) =
  if state.run.running() or state.project.kind == missingSource: return
  if state.dirty():
    state.error = "Save open changes before running the project."
    return
  if not confirmRun("Run this project as trusted Nim code?"): return
  let previous = state.run.output
  state.run.beginRun(state.project.path)
  state.showHelp = false
  state.attachTask(previous, false)
  if state.files.len > 0:
    state.views[state.active].ensureCaret(state.files[state.active].document, state.area())

proc isWelcome(state: Workspace): bool =
  state.project.kind == missingSource and not state.showHelp

proc actionHeight(action: Action): int =
  if action.y == 216 and action.kind in {newProject, openFolder, openFile, toggleExamples}: 88
  else: 30

proc actions(state: Workspace): seq[Action] =
  if state.isWelcome():
    result = @[(newProject, 0, "New project", 40, 216, 124),
               (openFolder, 0, "Open folder", 172, 216, 124),
               (openFile, 0, "Open file", 304, 216, 124),
               (toggleExamples, 0, "Examples", 436, 216, 124)]
    for i, label in recentLabels(state.recentPaths):
      result.add((openRecent, i, label[1..^1], 614, 157 + 38 * i, 310))
    result.add((openHelp, 0, "Help", 40, 364, 88))
    result.add((openMenu, 7, "Settings", 874, 14, 46))
    return

  result = @[(newProject, 0, "New project", 332, 12, 38),
             (openFolder, 0, "Open folder", 376, 12, 38),
             (openFile, 0, "Open file", 420, 12, 38),
             (toggleExamples, 0, "Examples", 726, 12, 82),
             (returnHome, 0, "Home", 14, 12, 38)]
  if state.showHelp:
    result.add((previousHelp, 0, "Previous", state.sidebarSize + 22, 418, 92))
    result.add((nextHelp, 0, "Next", state.sidebarSize + 126, 418, 92))
  elif state.project.kind == folderSource:
    if state.files.len > 0 and not state.activePreview:
      result.add((saveFile, 0, "Save", 466, 12, 38))
      result.add((findText, 0, "Find", 510, 12, 38))
      result.add((reloadFile, 0, "Reload from disk", 554, 12, 38))
    let tabCount = state.files.len + ord(state.previewPath.len > 0)
    let tabWidth = min(158, (width - state.sidebarSize - 16) div max(1, tabCount))
    for index, file in state.files:
      let marker = if file.document.dirty(): "* " else: ""
      let x = state.sidebarSize + 9 + index * tabWidth
      result.add((showTab, index, marker & windowTitle(file.relativePath.extractFilename),
                  x, 75, tabWidth - 24))
      result.add((closeSourceTab, index, "Close tab", x + tabWidth - 24, 75, 22))

    if state.previewPath.len > 0:
      let x = state.sidebarSize + 9 + state.files.len * tabWidth
      result.add((showPreview, 0, windowTitle(state.previewPath.extractFilename), x, 75, tabWidth - 24))
      result.add((closePreview, 0, "Close preview", x + tabWidth - 24, 75, 22))
    if state.activePreview and state.previewPath.toLowerAscii.endsWith(".svg"):
      result.add((editPreviewSource, 0, "Edit SVG", 466, 12, 81))
    if state.activePreview:
      result.add((refreshPreview, 0, "Reload preview", 554, 12, 38))
      if resourceKind(state.previewPath) == recording:
        result.add((playPreview, 0, if state.previewPlaying: "Stop audio" else: "Play audio", 466, 12, 81))
    result.add((quickOpen, 0, "Quick open  ·  Ctrl+P", 600, 12, 34))
  if state.project.kind != missingSource and not state.showHelp:
    if state.run.running() and not state.run.exporting:
      result.add((stopProject, 0, "Stop  ·  Shift+Esc", 65, 12, 48))
    elif not state.run.running():
      result.add((runProject, 0, "Run  ·  Ctrl+Enter", 65, 12, 48))
      result.add((validateProject, 0, "Check project", 120, 12, 38))
      result.add((buildProject, 0, "Build application", 164, 12, 38))
      result.add((exportProject, 0, "Export ZIP", 208, 12, 38))
    result.add((toggleConsole, 0, "Console", 640, 12, 76))
    if state.showConsole:
      let top = editArea.y + editArea.height - consoleHeight
      for index, caption in ["Console", "Terminal", "Problems"]:
        result.add((selectPane, index, caption, state.sidebarSize + 8 + index * 85, top + 1, 81))
      if state.pane == terminalPane:
        result.add((focusCommand, 0, "", state.sidebarSize + 8, editArea.y + editArea.height - 32,
                    width - state.sidebarSize - 16))
    if state.project.kind == folderSource:
      result.add((toggleTree, 0, if state.showTree: "Recents" else: "Files", 12, 84, 72))
      if state.showTree:
        result.add((toggleResources, 0, if state.tree.resources: "Project" else: "Assets", 88, 84, 66))
        result.add((newSource, 0, "New source", 12, 120, 30))
        result.add((openSource, 0, "Open project file", 46, 120, 30))
        result.add((newFolder, 0, "New folder", 80, 120, 30))
        if state.tree.selected.len > 0:
          result.add((renameSelection, 0, "Rename", 12, 153, 52))
          result.add((duplicateSelection, 0, "Copy", 66, 153, 44))
          result.add((deleteSelection, 0, "Delete", 112, 153, 50))
        for row in 0..<min(11, state.tree.items.len - state.tree.first):
          let index = state.tree.first + row
          let item = state.tree.items[index]
          let inset = min(8, item.depth) * 10
          result.add((showTreeItem, index, state.tree.caption(item), 8 + inset,
                      190 + 30 * row, state.sidebarSize - 16 - inset))
      else:
        for i, label in recentLabels(state.recentPaths):
          result.add((openRecent, i, label[1..^1], 8, 150 + 32 * i, state.sidebarSize - 16))
  result.add((openMenu, 7, "Settings", 816, 12, 48))
  result.add((openHelp, 0, "Help", 890, 12, 58))

  for index, caption in ["File", "Edit", "Selection", "View", "Go", "Run"]:
    result.add((openMenu, index + 1, caption, 292 + index * 66, 43, 66))
  if state.files.len > 0 and not state.activePreview and not state.showHelp:
    result.add((shortcut, 0, "Undo  ·  Ctrl+Z", 696, 43, 36))
    result.add((shortcut, 1, "Redo  ·  Ctrl+Y", 738, 43, 36))

const shortcutKeys = ["z", "y", "x", "c", "v", "a", "h", "g"]

proc menuActions(state: Workspace): seq[Action] =
  let available = state.actions()
  let left = if state.menu == 7: width - 249 else: 292 + (state.menu - 1) * 66
  let top = if state.isWelcome(): 47 else: 75
  template item(kind: ActionKind; index: int; caption: string) =
    result.add((kind, index, caption, left, top + result.len * 30, 230))
  template existing(wanted: ActionKind; caption: string) =
    for action in available:
      if action.kind == wanted:
        item(wanted, action.index, caption)
        break
  let editingSource = state.files.len > 0 and not state.activePreview and not state.showHelp
  case state.menu
  of 1:
    item(newProject, 0, "New project…")
    item(openFolder, 0, "Open folder…")
    item(openFile, 0, "Open file…")
    existing(saveFile, "Save")
    existing(exportProject, "Export project…")
  of 2:
    if editingSource:
      for index, caption in ["Undo", "Redo", "Cut", "Copy", "Paste"]:
        item(shortcut, index, caption)
      item(findText, 0, "Find…")
      item(shortcut, 6, "Replace…")
  of 3:
    if editingSource: item(shortcut, 5, "Select all")
  of 4:
    existing(toggleTree, "Toggle project explorer")
    existing(toggleConsole, "Toggle output panel")
    item(toggleExamples, 0, "Example library")
    item(openHelp, 0, "Help")
    item(openMenu, 7, "Settings")
  of 5:
    existing(quickOpen, "Open project file…")
    if editingSource: item(shortcut, 7, "Go to line…")
  of 6:
    existing(runProject, "Run project")
    existing(stopProject, "Stop project")
    existing(validateProject, "Check project")
    existing(buildProject, "Build application…")
  of 7:
    item(changeTheme, 0, if lightEnabled: "Theme · Light" else: "Theme · Dark")
    item(changeHighlight, 0, if highlightCode: "Syntax highlighting · On" else: "Syntax highlighting · Off")
    for index, font in codeFonts:
      item(changeFont, index, (if index == codeFont: "✓  " else: "     ") & font)
  else: discard

proc editorShortcut(state: var Workspace; key: string; shift: bool): bool
proc hasEditor(state: Workspace): bool
proc closeTab(state: var Workspace; index: int)

proc submitCommand(state: var Workspace) =
  let command = strutils.strip(state.command.text())
  if command.len == 0 or state.run.running(): return
  let args = parseCmdLine(command)
  const allowed = ["--help", "-h", "--version", "doctor", "info", "check", "pack",
                   "verify", "build", "export", "verify-export", "extract-export", "run", "smoke"]
  if args.len == 0 or args[0] notin ["mink", "neomink"] or
      (args.len > 1 and args[1] notin allowed):
    state.error = "Enter a Mink command, such as mink check ., mink build or mink --help."
    return
  if args.len > 1 and args[1] in ["run", "smoke", "build", "export", "pack"] and state.dirty():
    state.error = "Save open changes before running this command."
    return
  if args.len > 1 and args[1] in ["run", "smoke"] and
      not confirmRun("Run this project as trusted Nim code?"): return
  let cwd = if state.root.len > 0: state.root else: state.project.path.parentDir()
  let previous = state.run.output
  state.run.beginCommand(args[1..^1], cwd, command)
  state.attachTask(previous, true)
  if state.commandHistory.len == 32: state.commandHistory.delete(0)
  state.commandHistory.add(command)
  state.historyIndex = state.commandHistory.len
  state.command = initDocument("")
  state.consoleOffset = 0
  state.error = ""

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
  state.commandFocused = false
  try:
    case action.kind
    of returnHome:
      if state.project.kind != missingSource and state.run.running():
        state.error = "Stop the current task before returning home."
      elif state.permitClose():
        state = Workspace(recentPaths: state.recentPaths, sidebarSize: state.sidebarSize,
                          run: ProjectRun(status: -1), command: initDocument(""))
    of closeSourceTab:
      state.closeTab(action.index)
    of refreshPreview: inc state.previewRevision
    of playPreview: discard
    of quickOpen:
      let path = promptText("Quick open", "Enter a file path relative to the project folder")
      if path.len > 0:
        state.selectFile(absolutePath(path, state.root))
        state.showHelp = false
    of showPreview:
      state.activePreview = true
      state.editing = false
    of closePreview:
      state.previewPath = ""
      state.activePreview = false
      state.editing = not state.activePreview and state.files.len > 0
    of editPreviewSource:
      state.selectFile(state.root / state.previewPath, textOnly = true)
    of focusCommand:
      state.pane = terminalPane
      state.commandFocused = true
      state.editing = false
    of buildProject:
      state.startBuild()
    of validateProject:
      if state.run.running(): return
      let source = if state.root.len > 0: "." else: state.project.path
      let previous = state.run.output
      state.run.beginCommand(["check", source], state.root,
                             quoteShellCommand(["mink", "check", source]))
      state.attachTask(previous, false)
      if state.files.len > 0:
        state.views[state.active].ensureCaret(state.files[state.active].document, state.area())
    of toggleExamples:
      launchWindow(["--example-catalog"])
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
    of openHelp:
      state.suggestions.setLen(0)
      state.showHelp = not state.showHelp
      state.editing = not state.showHelp and not state.activePreview and state.files.len > 0
    of openMenu:
      state.menu = if state.menu == action.index: 0 else: action.index
      state.menuFocus = 0
      if state.menu != 0 and state.menuActions().len == 0:
        state.menu = 0
        state.error = "No commands available in this view."
    of changeTheme:
      toggleTheme()
    of changeHighlight:
      setEditorPreferences(codeFont, not highlightCode)
    of changeFont:
      setEditorPreferences(action.index, highlightCode)
    of selectPane:
      state.pane = BottomPane(action.index)
      state.consoleOffset = 0
    of shortcut:
      state.editing = state.hasEditor()
      discard state.editorShortcut(shortcutKeys[action.index], false)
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
      if not item.folder:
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
        if state.previewPath == selected or state.previewPath.startsWith(selected & "/"):
          raise newException(IOError, "Close the preview before moving or deleting this item.")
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
      let path = choosePath(workspaceFile)
      if path.len > 0: state.selectFile(absolutePath(path, state.root))
    of newSource:
      if state.files.len == 8:
        raise newException(IOError, "Close a tab before adding another source file.")
      let path = promptText("New Nim source", "Enter a new project-relative .nim file")
      if path.len > 0:
        state.files.add(createSource(state.root, path))
        state.views.add(EditorView())
        state.active = state.files.high
        state.activePreview = false
        state.editing = true
    of showTab:
      state.active = action.index
      state.activePreview = false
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

proc iconFor(action: Action): tuple[visible: bool, value: Icon] =
  case action.kind
  of returnHome: (true, homeIcon)
  of runProject: (true, playIcon)
  of stopProject: (true, stopIcon)
  of newProject, newSource: (true, newIcon)
  of openFolder: (true, folderIcon)
  of openFile, openSource: (true, fileIcon)
  of saveFile: (true, saveIcon)
  of findText, quickOpen: (true, searchIcon)
  of reloadFile, refreshPreview: (true, reloadIcon)
  of exportProject: (true, exportIcon)
  of validateProject: (true, checkIcon)
  of closeSourceTab, closePreview: (true, closeIcon)
  of newFolder: (true, newFolderIcon)
  of toggleExamples: (true, libraryIcon)
  of buildProject: (true, buildIcon)
  of openMenu: (action.index == 7, settingsIcon)
  of shortcut: (action.index in 0..1, if action.index == 0: undoIcon else: redoIcon)
  else: (false, homeIcon)

proc renderActions(display: ptr Display; state: Workspace; actions: seq[Action]) =
  let pointer = display.pointer()
  var tooltip = ""
  for i, action in actions:
    if action.kind == focusCommand: continue
    let h = action.actionHeight()
    let hovered = pointer.inside and pointer.x >= action.x.float and
      pointer.x < (action.x + action.w).float and pointer.y >= action.y.float and
      pointer.y < (action.y + h).float
    let activeTab = if state.activePreview: action.kind in {showPreview, closePreview}
                    else: action.kind in {showTab, closeSourceTab} and state.active == action.index
    let icon = iconFor(action)
    let focused = not state.editing and not state.commandFocused and i == state.focus
    let selected = action.kind == showTreeItem and state.tree.items[action.index].path == state.tree.selected
    let primary = action.kind in {runProject, stopProject}
    let activePane = action.kind == selectPane and action.index == ord(state.pane)
    let tint = if primary: [255.cint, 255, 255, 255] else: ink
    if activeTab:
      display.box(action.x, action.y, action.w, h, editor)
      display.box(action.x, action.y, action.w, 2, accent)
    if hovered or selected or focused or primary or activePane:
      let fill = if primary:
                   (if hovered: [151.cint, 50, 11, 255] else: [174.cint, 59, 10, 255])
                 else: palette.selection
      display.roundedRect(action.x + 1, action.y + 2, action.w - 2, h - 4, 7, fill)
    if focused or activePane: display.box(action.x, action.y + h - 2, action.w, 2, accent)
    if h > 30:
      display.drawIcon(icon.value, action.x + action.w div 2, action.y + 28, 39, tint)
      let labelWidth = int(textCursorX(action.label, 1, action.label.len))
      display.label(action.label, action.x + (action.w - labelWidth) div 2, action.y + 57)
    elif action.w <= 48 and icon.visible:
      display.drawIcon(icon.value, action.x + action.w div 2, action.y + 15,
                       if action.kind in {closeSourceTab, closePreview}: 12 else: 21, tint)
      if hovered or focused: tooltip = action.label
    else:
      display.setClip(action.x + 6, action.y + 2, action.w - 12, h - 4)
      display.label(action.label, action.x + 7, action.y + 7)
      display.resetClip()
  if tooltip.len > 0:
    display.box(0, height - 29, 174, 29, panel)
    display.setClip(8, height - 29, 158, 29)
    display.label(tooltip, 12, height - 24, secondary)
    display.resetClip()

proc renderMenu(display: ptr Display; state: Workspace) =
  if state.menu == 0: return
  let items = state.menuActions()
  if items.len == 0: return
  let first = items[0]
  display.roundedRect(first.x - 5, first.y - 3, first.w + 10, items.len * 30 + 6, 8, border)
  display.roundedRect(first.x - 4, first.y - 2, first.w + 8, items.len * 30 + 4, 7, panel)
  let pointer = display.pointer()
  for index, action in items:
    let hovered = pointer.inside and pointer.x >= action.x.float and
      pointer.x < (action.x + action.w).float and pointer.y >= action.y.float and
      pointer.y < (action.y + 30).float
    if hovered or index == state.menuFocus:
      display.roundedRect(action.x, action.y + 1, action.w, 28, 5, palette.selection)
    display.label(action.label, action.x + 10, action.y + 7)

proc render(display: ptr Display; state: Workspace; actions: seq[Action]; version: string; preview: ResourcePreview; previewError: string) =
  display.clear(background)
  let split = state.sidebarSize
  if state.isWelcome():
    display.box(0, 0, width, 58, panel)
    display.box(0, 57, width, 1, border)
    display.box(40, 56, 78, 2, accent)
    display.drawText("NeoMink", 40, 12, 2, ink)
    display.drawText("Projects", 40, 115, 2, ink)
    display.box(587, 95, 1, height - 151, border)
    display.label("Recent projects", 621, 117, accent)
    if state.recentPaths.len == 0:
      display.label("Projects you open will appear here.", 621, 165, secondary)
    display.box(0, height - 32, width, 1, border)
    display.label("NeoMink " & version, 40, height - 25, secondary)
    if state.error.len > 0:
      display.setClip(212, height - 30, width - 224, 29)
      display.label(windowTitle(state.error), 212, height - 25, errorInk)
      display.resetClip()
    display.renderActions(state, actions)
    display.renderMenu(state)
    display.present()
    return

  display.box(0, 0, width, 74, panel)
  display.box(split, 73, width - split, 1, border)
  for divider in [57, 270, 630]: display.box(divider, 17, 1, 23, border)
  display.box(0, 61, split, height - 91, panel)
  display.box(split, 61, 1, height - 91, border)
  display.box(split + 1, 106, width - split - 1, height - 136, palette.editor)
  display.box(0, height - 30, width, 1, border)
  display.label("Minkify", 12, height - 24, secondary)
  display.label("NeoMink", 12, 44, ink)
  if state.showTree:
    display.label(if state.tree.resources: "Assets" else: "Project", 12, 64, secondary)
    display.setClip(65, 61, split - 73, 20)
    display.label(windowTitle(state.project.path.extractFilename), 65, 64)
    display.resetClip()
  else:
    display.label("Recent projects", 12, 64, secondary)

  if state.showHelp:
    let section = helpSections[state.helpPage]
    display.label("NeoMink help", split + 22, 98, secondary)
    display.label(section.title, split + 22, 143)
    for index, line in section.lines:
      display.label(line, split + 22, 181 + 30 * index)
  elif state.activePreview:
    if previewError.len > 0:
      display.setClip(split + 20, sourceTop, width - split - 30, 65)
      display.label(windowTitle(state.previewPath), split + 24, sourceTop + 10)
      display.label(windowTitle(previewError), split + 24, sourceTop + 38, errorInk)
      display.resetClip()
    else:
      display.render(preview, state.area())
  elif state.files.len > 0:
    display.render(state.views[state.active], state.files[state.active].document,
                   state.area(), state.editing, state.composition,
                   state.files[state.active].relativePath.toLowerAscii.endsWith(".nim"))
  elif state.project.kind == folderSource:
    display.label("Open a Nim file from the project panel.", split + 24, 140, secondary)
  elif state.project.kind == packageSource:
    display.label("Package", split + 16, 100)
    display.label("Select Run to execute this package with your approval.", split + 16, 151)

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

  if state.showConsole and not state.showHelp:
    let y = editArea.y + editArea.height - consoleHeight
    display.box(split + 1, y, width - split - 1, consoleHeight, panel)
    display.box(split + 1, y, width - split - 1, 1, border)
    let status = if state.run.stopping: "Stopping"
                 elif state.run.running(): (if state.run.exporting: "Packaging" else: "Running")
                 elif state.run.status == 0: "Completed"
                 elif state.run.status > 0: "Failed (exit " & $state.run.status & ")"
                 else: "Ready"
    display.label(if state.pane == terminalPane: "Mink CLI"
                  elif state.terminalTask: "" else: status,
                  split + 277, y + 8, secondary)
    display.setClip(split + 8, y + 32, width - split - 16, consoleRows * consoleRowHeight)
    let lines = state.consoleLines()
    if state.pane == problemsPane and lines.len == 0:
      display.label("No source diagnostics.", split + 12, y + 35, secondary)
    for index, line in lines:
      if line.len == 0: continue
      let output = if validateUtf8(line) == -1: line.runeSubStr(0, 170) else: "[non-UTF-8 output]"
      display.drawCode(windowTitle(output, " "), split + 12, y + 32 + consoleRowHeight * index, if ".nim(" in line: accent else: ink)
    display.resetClip()
    if state.pane == terminalPane:
      let inputY = editArea.y + editArea.height - 32
      let inputX = split + 34
      display.box(split + 8, inputY, width - split - 16, 29, editor)
      if state.commandFocused: display.box(split + 8, inputY, 2, 29, accent)
      display.drawCode("$", split + 16, inputY + 5, accent)
      let command = state.command.text()
      let visible = command.runeSubStr(max(0, command.runeLen - 60))
      let caret = state.command.selection().caret - (command.len - visible.len)
      display.setClip(inputX, inputY, width - inputX - 16, 29)
      display.drawCode(if command.len == 0 and not state.commandFocused: "mink --help" else: visible,
                       inputX, inputY + 5, if command.len == 0: secondary else: ink)
      if state.commandFocused and caret >= 0:
        let x = inputX + int(codeCursorX(visible, caret))
        display.box(x, inputY + 5, 1, 17, accent)
        display.setTextInputArea(clamp(x, inputX, width - 25).cint, (inputY + 5).cint, 20, 18, 0)
      display.resetClip()

  display.setClip(176, height - 29, width - 188, 28)
  if state.error.len > 0:
    display.label(windowTitle(state.error), 176, height - 24, errorInk)
  else:
    let status = case state.project.kind
      of missingSource: "Ready"
      of folderSource:
        if state.activePreview: state.previewPath & "  |  Preview"
        elif state.files.len == 0: "No source file open"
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
  display.renderActions(state, actions)
  display.renderMenu(state)
  display.present()

proc closeTab(state: var Workspace; index: int) =
  if state.files[index].document.dirty() and
      not confirmDiscard("Discard unsaved changes in this file?"): return
  state.files.delete(index)
  state.views.delete(index)
  if index < state.active: dec state.active
  state.active = max(0, min(state.active, state.files.high))
  state.focus = min(state.focus, state.actions().high)
  state.editing = not state.activePreview and state.files.len > 0
  state.composition = ""

proc hasEditor(state: Workspace): bool =
  state.files.len > 0 and not state.activePreview and not state.showHelp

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
  if key == "p" and state.project.kind == folderSource:
    state.activate((quickOpen, 0, "", 0, 0, 0))
    return true
  if key == "w" and state.activePreview:
    state.activate((closePreview, 0, "", 0, 0, 0))
    return true
  if key == "tab" and state.files.len > 1 and state.hasEditor():
    let step = if shift: state.files.len - 1 else: 1
    state.active = (state.active + step) mod state.files.len
    state.composition = ""
    return true
  if not state.hasEditor(): return false
  case key
  of "g":
    let value = promptText("Go to line", "Enter a line number in the current file")
    if value.len > 0:
      let doc = addr state.files[state.active].document
      let line = parseInt(value)
      if line < 1 or line > doc[].lineCount():
        raise newException(ValueError, "Choose an existing line.")
      doc[].moveCaret(doc[].lineStart(line - 1))
      state.editing = true
  of "space":
    if not state.editing: return false
    state.requestCompletion()
  of "s":
    if shift:
      for file in state.files.mitems: file.writeSource(state.root)
    else: state.files[state.active].writeSource(state.root)
  of "f": state.findSelection()
  of "h": state.replaceSelection()
  of "w": state.closeTab(state.active)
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
  of "enter":
    let caret = document[].selection().caret
    let line = document[].positionLine(caret)
    let leading = document[].lineText(line)
    var indentation = ""
    for ch in leading:
      if ch notin {' ', '\t'} or indentation.len >= caret - document[].lineStart(line): break
      indentation.add(ch)
    let before = strutils.strip(document[].text()[document[].lineStart(line)..<caret])
    if before.endsWith(":") or before.endsWith("="): indentation.add("  ")
    discard document[].insert("\n" & indentation)
  of "tab": discard document[].insert("  ")
  of "backspace", "delete": document[].erase(key == "backspace")
  of "left", "right", "up", "down", "pageup", "pagedown", "home", "end":
    document[].reposition(key, shift, state.area().height div rowHeight)
  else: return
  state.views[state.active].ensureCaret(document[], state.area())

proc workspaceHome*(version, icon: string; initial = ""): int =
  restoreTheme()
  restoreEditorPreferences()
  var state = Workspace(recentPaths: readRecent(), run: ProjectRun(status: -1), sidebarSize: sidebar, command: initDocument(""))
  if initial.len > 0: state.tryOpenProject(initial)
  let display = openDisplay("NeoMink", width, height, true)
  defer: display.close()
  display.maximize()
  var preview: ResourcePreview
  var previewKey, previewError: string
  var previewRevision = -1
  defer: preview.release(display)
  defer: state.run.finish()
  display.enableProjectDrop()
  if icon.len > 0: display.setWindowIcon(icon.cstring)
  display.setTextInput(state.menu == 0 and (state.editing or state.commandFocused))
  display.render(state, state.actions(), version, preview, previewError)
  var selecting = false
  var clickAnchor = 0
  var resizing = false
  while true:
    reapWindows()
    let actions = state.actions()
    let menuItems = state.menuActions()
    display.beginInput()
    var chosen = -1
    var dropped = ""
    var redraw = state.run.poll()
    if state.previewPlaying and not preview.playing():
      state.previewPlaying = false
      redraw = true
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
      if state.menu != 0:
        if kind == pressed:
          case key
          of "escape": state.menu = 0
          of "up", "down", "tab":
            if menuItems.len > 0:
              let step = if key == "up": menuItems.len - 1 else: 1
              state.menuFocus = (state.menuFocus + step) mod menuItems.len
          of "enter", "space":
            state.menu = 0
            if menuItems.len > 0: state.activate(menuItems[state.menuFocus])
          else: discard
        continue
      if state.commandFocused and kind == enteredText:
        if key.len <= 4096 - state.command.text().len and '\n' notin key and '\r' notin key:
          discard state.command.insert(key)
        continue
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
      if state.commandFocused:
        case key
        of "enter":
          if kind == pressed:
            try: state.submitCommand()
            except CatchableError as err: state.error = err.msg
        of "escape", "tab", "f6":
          if key == "escape" and shift and state.run.running():
            state.run.stop()
          else:
            state.commandFocused = false
            state.editing = state.hasEditor()
        of "left", "right", "home", "end":
          state.command.reposition(key, shift, 1)
        of "backspace", "delete":
          state.command.erase(key == "backspace")
        of "up", "down":
          state.historyIndex = clamp(state.historyIndex + (if key == "up": -1 else: 1),
                                     0, state.commandHistory.len)
          let command = if state.historyIndex < state.commandHistory.len:
                          state.commandHistory[state.historyIndex] else: ""
          state.command = initDocument(command)
          state.command.moveCaret(command.len)
        of "v":
          if control:
            let value = clipboardText(4096)
            if value.len <= 4096 - state.command.text().len and '\n' notin value and '\r' notin value:
              discard state.command.insert(value)
        of "a":
          if control: state.command.select(0, state.command.text().len)
        else: discard
        continue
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
        of "grave":
          if state.project.kind != missingSource and not state.showHelp:
            state.showConsole = true
            state.pane = terminalPane
            state.consoleOffset = 0
            state.commandFocused = true
            state.editing = false
        else: discard
        if chosen >= 0: break
        continue
      case key
      of "escape":
        if shift and state.run.running():
          state.run.stop()
        elif state.showHelp:
          state.showHelp = false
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
        chosen = min(state.focus, actions.high)
        break
    if dropped.len > 0:
      state.suggestions.setLen(0)
      if state.project.kind == folderSource and fileExists(dropped) and
          absolutePath(dropped).isRelativeTo(state.root) and locateProject(dropped).kind == missingSource:
        try: state.selectFile(dropped)
        except CatchableError as err: state.error = err.msg
      else:
        state.tryOpenProject(dropped)
      state.focus = 0
      selecting = false
    else:
      let pointer = display.pointer()
      if state.menu != 0:
        if pointer.inside and display.mouseButton(mouseEnded, 0):
          let menu = state.menu
          state.menu = 0
          for action in menuItems:
            if pointer.x >= action.x.float and pointer.x < (action.x + action.w).float and
                pointer.y >= action.y.float and pointer.y < (action.y + action.actionHeight()).float:
              state.activate(action)
              break
          if state.menu == 0:
            for action in actions:
              if action.kind == openMenu and action.index != menu and
                  pointer.x >= action.x.float and pointer.x < (action.x + action.w).float and
                  pointer.y >= action.y.float and pointer.y < (action.y + action.actionHeight()).float:
                state.activate(action)
                break
        display.setTextInput(state.menu == 0 and (state.editing or state.commandFocused))
        if redraw: display.render(state, state.actions(), version, preview, previewError)
        sleep(16)
        continue
      if not state.isWelcome() and pointer.inside and pointer.y >= 85 and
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
      if state.activePreview and inEditor and display.wheelY() != 0:
        preview.scroll(int(display.wheelY() * 3), max(1, (editorBounds.height - 76) div rowHeight))
      if state.hasEditor() and inEditor and not resizing:
        let document = addr state.files[state.active].document
        let view = addr state.views[state.active]
        if display.mouseButton(mouseBegan, 0):
          state.suggestions.setLen(0)
          state.editing = true
          state.commandFocused = false
          selecting = true
          let position = view[].positionAt(document[], editorBounds, pointer.x, pointer.y)
          clickAnchor = if (display.modifiers() and 1) != 0: document[].selection().anchor else: position
          document[].select(clickAnchor, position)
        elif redraw and selecting:
          let position = view[].positionAt(document[], editorBounds, pointer.x, pointer.y)
          document[].select(clickAnchor, position)
        view[].top = clamp(view[].top - int(display.wheelY() * 3), 0,
                          max(0, document[].lineCount() - state.area().height div rowHeight))
      let firstConsoleLine = editArea.y + editArea.height - consoleHeight + 32
      if state.showConsole and display.wheelY() != 0 and pointer.inside and pointer.x > state.sidebarSize.float and
          pointer.y >= firstConsoleLine.float and pointer.y < (height - 30).float:
        state.consoleOffset = clamp(state.consoleOffset + int(display.wheelY() * 3), 0,
                                    max(0, state.paneLines().len - consoleRows))
      if display.mouseButton(mouseEnded, 0):
        if state.showConsole and not state.showHelp and state.project.kind == folderSource and
            pointer.inside and pointer.x > state.sidebarSize.float and pointer.y >= firstConsoleLine.float and pointer.y < (firstConsoleLine + consoleRows * consoleRowHeight).float and not selecting:
          let consoleRow = (int(pointer.y) - firstConsoleLine) div consoleRowHeight
          let lines = state.consoleLines()
          if consoleRow < lines.len:
            try: state.openDiagnostic(lines[consoleRow])
            except CatchableError as err: state.error = err.msg
        if pointer.inside and not selecting:
          for i, action in actions:
            if pointer.x >= action.x.float and pointer.x < (action.x + action.w).float and
               pointer.y >= action.y.float and pointer.y < (action.y + action.actionHeight()).float:
              chosen = i
              break
        selecting = false
      if chosen >= 0:
        state.suggestions.setLen(0)
        state.focus = chosen
        if actions[chosen].kind == playPreview:
          if not preview.toggleAudio(): state.error = "Could not play this audio preview."
          else: state.error = ""
          state.previewPlaying = preview.playing()
        else:
          state.activate(actions[chosen])
    if redraw:
      let requested = if state.previewPath.len > 0: state.root / state.previewPath else: ""
      if requested != previewKey or previewRevision != state.previewRevision:
        previewRevision = state.previewRevision
        state.previewPlaying = false
        preview.release(display)
        previewError = ""
        previewKey = requested
        if requested.len > 0:
          try:
            preview = if state.previewBinary: openBytes(state.root, state.previewPath)
                      else: loadPreview(display, state.root, state.previewPath)
          except CatchableError as err:
            previewError = err.msg
      display.setTextInput(state.menu == 0 and (state.editing or state.commandFocused))
      display.render(state, state.actions(), version, preview, previewError)
    sleep(16)
