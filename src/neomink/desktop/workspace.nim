import std/os
import ../platform/display
import ../project/config
from ../project/selection import locateProject, ProjectSource, missingSource, folderSource, packageSource
import ./[examples, launcher, palette, recent]
import ./editor/preview

const
  width = 960
  height = 620
  sidebar = 224
  sourceTop = 96
  lineHeight = 20
  visibleLines = 24

type
  Workspace = object
    project: ProjectSource
    lines, recentPaths: seq[string]
    firstLine, focus: int
    error: string
    showExamples: bool
  ActionKind = enum newProject, openFolder, openFile, toggleExamples, openRecent, copyExample
  Action = tuple[kind: ActionKind, index: int, label: string, x, y, w: int]

proc openProject(state: var Workspace; path: string) =
  let project = locateProject(path)
  if project.kind == missingSource:
    raise newException(IOError, "Choose a folder containing main.nim, main.nim itself, or a .mink package.")
  let lines = if project.kind == folderSource: readPreview(project.path) else: @[]
  state.project = project
  state.lines = lines
  state.firstLine = 0
  state.showExamples = false
  rememberRecent(project.path)
  state.recentPaths = readRecent()

proc tryOpenProject(state: var Workspace; path: string) =
  state.error = ""
  try: state.openProject(path)
  except CatchableError as err: state.error = err.msg

proc actions(state: Workspace): seq[Action] =
  result = @[(newProject, 0, "New", 12, 10, 65),
              (openFolder, 0, "Open folder", 85, 10, 100),
              (openFile, 0, "Open file", 193, 10, 90),
              (toggleExamples, 0, "Examples", 291, 10, 94)]
  for i, label in recentLabels(state.recentPaths):
    result.add((openRecent, i, label[1..^1], 12, 154 + 34 * i, 200))
  if state.showExamples:
    for i, example in foundations:
      result.add((copyExample, i, example.label, sidebar + 24, 100 + 38 * i, 260))

proc activate(state: var Workspace; action: Action) =
  state.error = ""
  try:
    case action.kind
    of toggleExamples:
      state.showExamples = not state.showExamples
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
      if path.len > 0: state.openProject(createExampleCopy(action.index, path))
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
  display.label("NeoMink " & version, width - 165, 18, secondary)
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
    display.box(action.x, action.y, action.w, 30, if i == state.focus: accent else: border)
    display.box(action.x + 1, action.y + 1, action.w - 2, 28, if hovered: palette.selection else: palette.editor)
    display.setClip(action.x + 8, action.y + 1, action.w - 16, 28)
    display.label(action.label, action.x + 8, action.y + 7)
    display.resetClip()

  if state.showExamples:
    display.label("Foundation examples", sidebar + 16, 58)
    display.label("Select an example to copy into a new folder.", sidebar + 300, 106, secondary)
  elif state.project.kind == folderSource:
    display.label("main.nim", sidebar + 16, 58)
    display.setClip(sidebar + 1, sourceTop, width - sidebar - 1, height - sourceTop - 32)
    for row in 0..<min(visibleLines, state.lines.len - state.firstLine):
      let index = state.firstLine + row
      let y = sourceTop + lineHeight * row
      display.drawCode($(index + 1), sidebar + 15, y, secondary)
      display.drawCode(state.lines[index], sidebar + 65, y, ink)
    display.resetClip()
  elif state.project.kind == packageSource:
    display.label("Package", sidebar + 16, 58)
    display.label("Package selected. Run it explicitly with mink run --trusted.", sidebar + 16, 110)
  else:
    display.label("Workspace", sidebar + 16, 58)
    display.label("Create a project, open a folder, or browse examples.", sidebar + 16, 110, secondary)

  display.setClip(12, height - 29, width - 24, 28)
  if state.error.len > 0:
    display.label(windowTitle(state.error), 12, height - 24, errorInk)
  else:
    let status = case state.project.kind
      of missingSource: "Ready"
      of folderSource: "main.nim  |  Read-only preview"
      of packageSource: "Package selected"
    display.label(status, 12, height - 24, secondary)
  display.resetClip()
  display.present()

proc workspaceHome*(version, icon: string; initial = ""): int =
  var state = Workspace(recentPaths: readRecent())
  if initial.len > 0: state.tryOpenProject(initial)
  let display = openDisplay("NeoMink", width, height, true)
  defer: display.close()
  display.enableProjectDrop()
  if icon.len > 0: display.setWindowIcon(icon.cstring)
  display.render(state, state.actions(), version)
  while true:
    let actions = state.actions()
    display.beginInput()
    var chosen = -1
    var dropped = ""
    var redraw = false
    while true:
      let (kind, key) = display.nextEvent()
      if kind == none: break
      redraw = true
      if kind == closing: return 0
      if kind == droppedFile:
        dropped = key
        break
      if kind notin {pressed, repeated}: continue
      let mods = display.modifiers()
      case key
      of "escape":
        if state.showExamples:
          state.showExamples = false
          state.focus = 3
          break
        else: return 0
      of "tab":
        if kind == pressed:
          let step = if (mods and 1) != 0: actions.len - 1 else: 1
          state.focus = (state.focus + step) mod actions.len
      of "enter", "space":
        if kind == pressed: chosen = state.focus
      of "n", "o":
        if kind == pressed and (mods and 2) != 0:
          chosen = if key == "n": 0 else: 1
      of "up": dec state.firstLine
      of "down": inc state.firstLine
      of "pageup": state.firstLine -= visibleLines
      of "pagedown": state.firstLine += visibleLines
      of "home": state.firstLine = 0
      of "end": state.firstLine = state.lines.len
      else: discard
      if chosen >= 0: break
    if dropped.len > 0:
      state.tryOpenProject(dropped)
      state.focus = 0
      display.render(state, state.actions(), version)
      continue
    let pointer = display.pointer()
    if pointer.inside and display.mouseButton(mouseEnded, 0):
      for i, action in actions:
        if pointer.x >= action.x.float and pointer.x < (action.x + action.w).float and
           pointer.y >= action.y.float and pointer.y < (action.y + 30).float:
          chosen = i
          break
    if pointer.inside and pointer.x > sidebar.float and not state.showExamples:
      state.firstLine -= int(display.wheelY() * 3)
    state.firstLine = clamp(state.firstLine, 0, max(0, state.lines.len - visibleLines))
    if chosen >= 0:
      state.focus = chosen
      state.activate(actions[chosen])
    if redraw: display.render(state, state.actions(), version)
    sleep(16)
