import std/[os, posix, tempfiles]
import ../platform/[display, private_file]

type Colors = object
  background, panel, editor, border, ink, secondary, accent, selection, errorInk: Rgba

const
  dark = Colors(background: [25.cint, 27, 32, 255], panel: [33.cint, 35, 41, 255],
                editor: [19.cint, 21, 26, 255], border: [65.cint, 71, 80, 255],
                ink: [248.cint, 247, 243, 255], secondary: [188.cint, 195, 208, 255],
                accent: [255.cint, 132, 46, 255], selection: [82.cint, 49, 34, 255],
                errorInk: [255.cint, 112, 124, 255])
  light = Colors(background: [244.cint, 245, 246, 255], panel: [233.cint, 236, 239, 255],
                 editor: [255.cint, 255, 255, 255], border: [205.cint, 210, 216, 255],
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
