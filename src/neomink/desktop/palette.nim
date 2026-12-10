import std/[os, posix, tempfiles]
import ../platform/[display, private_file]

type Colors = object
  background, panel, editor, border, ink, secondary, accent, selection, errorInk: Rgba
  rail, surface, actionFill, actionHover, actionInk: Rgba

const
  dark = Colors(background: [17.cint, 24, 37, 255], panel: [23.cint, 32, 49, 255],
                editor: [13.cint, 20, 33, 255], border: [39.cint, 53, 74, 255],
                ink: [236.cint, 243, 253, 255], secondary: [156.cint, 175, 199, 255],
                accent: [255.cint, 153, 113, 255], selection: [49.cint, 70, 99, 255],
                errorInk: [255.cint, 131, 146, 255], rail: [10.cint, 16, 28, 255],
                surface: [32.cint, 45, 66, 255], actionFill: [157.cint, 52, 35, 255],
                actionHover: [177.cint, 65, 44, 255], actionInk: [255.cint, 249, 243, 255])
  light = Colors(background: [235.cint, 240, 248, 255], panel: [226.cint, 233, 245, 255],
                 editor: [249.cint, 251, 255, 255], border: [193.cint, 205, 224, 255],
                 ink: [20.cint, 34, 55, 255], secondary: [67.cint, 87, 115, 255],
                 accent: [156.cint, 52, 32, 255], selection: [206.cint, 222, 247, 255],
                 errorInk: [163.cint, 40, 59, 255], rail: [216.cint, 228, 244, 255],
                 surface: [220.cint, 230, 245, 255], actionFill: [157.cint, 52, 35, 255],
                 actionHover: [177.cint, 65, 44, 255], actionInk: [255.cint, 249, 243, 255])

var
  activePalette = dark
  lightEnabled*: bool

template background*: Rgba = activePalette.background
template panel*: Rgba = activePalette.panel
template editor*: Rgba = activePalette.editor
template border*: Rgba = activePalette.border
template ink*: Rgba = activePalette.ink
template secondary*: Rgba = activePalette.secondary
template accent*: Rgba = activePalette.accent
template selection*: Rgba = activePalette.selection
template errorInk*: Rgba = activePalette.errorInk

template rail*: Rgba = activePalette.rail
template surface*: Rgba = activePalette.surface
template actionFill*: Rgba = activePalette.actionFill
template actionHover*: Rgba = activePalette.actionHover
template actionInk*: Rgba = activePalette.actionInk

proc chooseTheme(enabled: bool) =
  lightEnabled = enabled
  activePalette = if enabled: light else: dark

proc preference(): string =
  let configured = getEnv("XDG_CONFIG_HOME")
  let directory = if configured.isAbsolute(): configured else: getHomeDir() / ".config"
  directory / "neomink" / "theme"

proc restoreTheme*() =
  let descriptor = openPrivateFile(preference())
  if descriptor < 0: return
  var input: File
  if not input.open(FileHandle(descriptor), fmRead):
    discard posix.close(descriptor)
    return
  defer: input.close()
  var value = newString(8)
  value.setLen(input.readBuffer(addr value[0], value.len))
  chooseTheme(value == "light\n")

proc toggleTheme*() =
  let destination = preference()
  createDir(destination.parentDir)
  let (file, temporary) = createTempFile("theme-", "", destination.parentDir)
  defer: discard tryRemoveFile(temporary)
  try:
    file.write(if lightEnabled: "dark\n" else: "light\n")
  finally:
    file.close()
  moveFile(temporary, destination)
  chooseTheme(not lightEnabled)

const codeFonts* = ["System monospace", "DejaVu Sans Mono", "Liberation Mono"]
var
  codeFont*: int
  highlightCode* = true

proc restoreEditorPreferences*() =
  codeFont = 0
  highlightCode = true
  let path = preference().parentDir / "editor"
  let descriptor = openPrivateFile(path)
  if descriptor >= 0:
    var input: File
    if input.open(FileHandle(descriptor), fmRead):
      defer: input.close()
      var value = newString(8)
      value.setLen(input.readBuffer(addr value[0], value.len))
      if value.len == 4 and value[0] in '0'..'2' and value[1] == ' ' and
          value[2] in {'0', '1'} and value[3] == '\n':
        codeFont = ord(value[0]) - ord('0')
        highlightCode = value[2] == '1'
    else:
      discard posix.close(descriptor)
  setCodeFont(codeFont.cint)

proc setEditorPreferences*(font: int; highlight: bool) =
  let directory = preference().parentDir
  createDir(directory)
  let (file, temporary) = createTempFile("editor-", "", directory)
  defer: discard tryRemoveFile(temporary)
  try:
    file.write($font & " " & $ord(highlight) & "\n")
  finally:
    file.close()
  moveFile(temporary, directory / "editor")
  codeFont = font
  highlightCode = highlight
  setCodeFont(font.cint)
