import std/[os, posix, tempfiles]
import ../platform/[display, private_file]

type Colors = object
  background, panel, editor, border, ink, secondary, accent, selection, errorInk: Rgba

const
  dark = Colors(background: [27.cint, 27, 29, 255], panel: [33.cint, 33, 36, 255],
                editor: [22.cint, 22, 24, 255], border: [47.cint, 47, 51, 255],
                ink: [248.cint, 247, 243, 255], secondary: [188.cint, 195, 208, 255],
                accent: [255.cint, 132, 46, 255], selection: [57.cint, 51, 48, 255],
                errorInk: [255.cint, 112, 124, 255])
  light = Colors(background: [244.cint, 245, 246, 255], panel: [233.cint, 236, 239, 255],
                 editor: [255.cint, 255, 255, 255], border: [218.cint, 220, 223, 255],
                 ink: [37.cint, 43, 50, 255], secondary: [82.cint, 96, 109, 255],
                 accent: [169.cint, 58, 0, 255], selection: [255.cint, 222, 194, 255],
                 errorInk: [168.cint, 49, 49, 255])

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
