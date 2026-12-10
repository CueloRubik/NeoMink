import std/[os, posix, tempfiles]
import ../platform/[display, private_file]

type Colors = object
  background, panel, editor, border, ink, secondary, accent, selection, errorInk: Rgba

const
  dark = Colors(background: [32.cint, 34, 40, 255], panel: [40.cint, 42, 49, 255],
                editor: [26.cint, 28, 33, 255], border: [65.cint, 71, 80, 255],
                ink: [225.cint, 229, 233, 255], secondary: [168.cint, 177, 188, 255],
                accent: [143.cint, 209, 186, 255], selection: [53.cint, 74, 71, 255],
                errorInk: [240.cint, 154, 150, 255])
  light = Colors(background: [244.cint, 245, 246, 255], panel: [233.cint, 236, 239, 255],
                 editor: [255.cint, 255, 255, 255], border: [205.cint, 210, 216, 255],
                 ink: [37.cint, 43, 50, 255], secondary: [82.cint, 96, 109, 255],
                 accent: [50.cint, 107, 85, 255], selection: [212.cint, 231, 223, 255],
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
