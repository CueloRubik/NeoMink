import std/[os, osproc, tempfiles]
import ../platform/display
import ./[examples, icons, palette]
import ./editor/[document, view]
import ../project/config
import ../runtime/loop

const categories = ["Foundations", "Shapes", "Animation", "Interfaces", "Administration"]

var children: seq[Process]

proc reapWindows*() =
  for index in countdown(children.high, 0):
    if children[index].peekExitCode() != -1:
      children[index].close()
      children.delete(index)

proc launchWindow*(args: openArray[string]) =
  children.add(startProcess(getAppFilename(), args = args, options = {poParentStreams}))

proc graphicsLab*(icon: string) =
  const source = staticRead("../../../examples/graphics-lab/main.nim")
  const manifest = staticRead("../../../examples/graphics-lab/neomink.json")
  let directory = createTempDir("neomink-graphics-lab-", "")
  defer: removeDir(directory)
  writeFile(directory / "main.nim", source)
  writeFile(directory / "neomink.json", manifest)
  runProject(loadProject(directory), icon = icon)

proc action(display: ptr Display; caption: string; x, y, w: int; selected = false) =
  let pointer = display.pointer()
  let hovered = pointer.inside and pointer.x >= float(x) and pointer.x < float(x + w) and
    pointer.y >= float(y) and pointer.y < float(y + 30)
  let fill = if selected or hovered: palette.selection else: panel
  display.roundedRect(x, y, w, 30, 7, fill)
  display.drawUi(caption, x + 12, y + 7, 13, ink)

proc clicked(display: ptr Display; x, y, w, h: int): bool =
  let pointer = display.pointer()
  display.mouseButton(mouseEnded, 0) and pointer.inside and
    pointer.x >= float(x) and pointer.x < float(x + w) and
    pointer.y >= float(y) and pointer.y < float(y + h)

proc libraryWindow*(icon: string; category = -1; lesson = -1): int =
  if category < -1 or category > categories.high or lesson < -1 or
      (lesson >= 0 and (category < 0 or lesson > examplesIn(ExampleCategory(category)).high)):
    return 2
  restoreTheme()
  restoreEditorPreferences()
  let preview = lesson >= 0
  let example = if preview: examplesIn(ExampleCategory(category))[lesson]
                else: default(Example)
  let width = if preview: 900 else: 440
  let height = if preview: 540 else: 416
  let title = if preview: example.label & " · NeoMink Example" else: "NeoMink Examples"
  let display = openDisplay(title, width, height, preview)
  defer: display.close()
  if icon.len > 0: display.setWindowIcon(icon.cstring)
  var page = category
  var focus = 0
  var showGuide = false
  var documents = [initDocument(example.source), initDocument(example.guide)]
  var views: array[2, EditorView]
  var redraw = true
  const firstRow = 83
  const pitch = 34
  let area: EditorArea = (12, 95, width - 24, height - 112)
  while true:
    reapWindows()
    if redraw:
      display.clear(background)
      display.fill([0.cfloat, 0.cfloat, width.cfloat, 48.cfloat], rail)
      display.drawIcon(libraryIcon, 24, 25, 23, accent)
      display.drawUi(if preview: example.label
                     elif page < 0: "Example library"
                     else: categories[page], 44, 10, 22, ink)
      display.fill([20.cfloat, 47.cfloat, (width - 40).cfloat, 1.cfloat], border)
      if preview:
        display.action("main.nim", 12, 55, 108, not showGuide)
        display.action("README.md", 126, 55, 120, showGuide)
        display.action("Save a copy…", width - 154, 55, 142)
        display.fill([area.x.cfloat, area.y.cfloat, area.width.cfloat, area.height.cfloat], editor)
        let tab = ord(showGuide)
        display.render(views[tab], documents[tab], area, false, "", not showGuide)
      else:
        if page < 0:
          display.drawText("Choose a category", 24, 59, 1, secondary)
          for i, group in categories:
            display.action(group & "  ›", 18, firstRow + i * pitch, width - 36, i == focus)
        else:
          display.action("‹ All categories", 18, 50, width - 36, focus == 0)
          for i, entry in examplesIn(ExampleCategory(page)):
            display.action(entry.label, 18, firstRow + i * pitch, width - 36, i + 1 == focus)
      display.present()
    redraw = false
    display.beginInput()
    var choice = -1
    while true:
      let (kind, key) = display.nextEvent()
      if kind == none: break
      redraw = true
      if kind == closing: return 0
      if kind notin {pressed, repeated}: continue
      if key == "escape":
        if preview or page < 0: return 0
        focus = page
        page = -1
      elif preview:
        case key
        of "tab": showGuide = not showGuide
        of "up", "down", "pageup", "pagedown":
          let tab = ord(showGuide)
          let rows = area.height div rowHeight
          let step = case key
            of "up": -1
            of "down": 1
            of "pageup": -rows
            else: rows
          views[tab].top = clamp(views[tab].top + step, 0, max(0, documents[tab].lineCount() - rows))
        else: discard
      else:
        let count = if page < 0: categories.len else: examplesIn(ExampleCategory(page)).len + 1
        case key
        of "up": focus = (focus + count - 1) mod count
        of "down", "tab": focus = (focus + 1) mod count
        of "enter", "space":
          if kind == pressed: choice = focus
        else: discard
    if preview:
      if display.clicked(12, 55, 108, 30): showGuide = false
      if display.clicked(126, 55, 120, 30): showGuide = true
      if display.clicked(width - 154, 55, 142, 30):
        try:
          let path = promptText("Save example copy", "Enter the path to a new folder for the example")
          if path.len > 0:
            let copy = createExampleCopy(lesson, path, ExampleCategory(category))
            launchWindow(["--workspace", copy])
        except CatchableError as err:
          showNotice(err.msg, error = true)
      let tab = ord(showGuide)
      let rows = area.height div rowHeight
      views[tab].top = clamp(views[tab].top - int(display.wheelY() * 3), 0,
                             max(0, documents[tab].lineCount() - rows))
    else:
      if page >= 0 and display.clicked(18, 50, width - 36, 30): choice = 0
      let count = if page < 0: categories.len else: examplesIn(ExampleCategory(page)).len
      for i in 0..<count:
        if display.clicked(18, firstRow + i * pitch, width - 36, 30):
          choice = i + ord(page >= 0)
          break
      if choice >= 0:
        if page < 0:
          page = choice
          focus = 1
        elif choice == 0:
          focus = page
          page = -1
        else:
          focus = choice
          try:
            launchWindow(["--example-preview", $page, $(choice - 1)])
          except CatchableError as err:
            showNotice(err.msg, error = true)
    sleep(16)
