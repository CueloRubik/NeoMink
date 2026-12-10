import std/[json, math, os, osproc, posix, streams, strutils, tables, tempfiles, unicode]
import compiler/[vm, vmdef]
import ../platform/[display, gamepads]
import ../project/[assets, audio_assets, config, images, json_assets, pcm, state]
import ./audio

type
  GameError* = object of CatchableError
  Phase* = enum
    preparing, configuring, loading, handlingInput, updating, drawing, shuttingDown
  TextureEntry = object
    native: ptr NativeTexture
    width, height, bytes: int
  ProjectFont = object
    native: ptr NativeFont
    path: string
  Session* = ref object
    display*: ptr Display
    pads: ptr Gamepads
    phase*: Phase
    quitRequested*: bool
    width*, height*: int
    windowConfig: Project
    persistentState: bool
    root, applicationId, stateId: string
    held*: seq[string]
    audioState: AudioState
    jsonStore: JsonStore
    textures: Table[int, TextureEntry]
    nextTexture, textureBytes: int
    fonts: Table[int, ProjectFont]
    nextFont: int

const live = {loading, handlingInput, updating, drawing}

proc requirePhase(session: Session; operation: string; phases: set[Phase]) =
  if session.phase notin phases:
    raise newException(GameError, operation & " called outside its supported phase")

proc color(args: VmArgs; offset: int): Rgba =
  for channel in 0..3:
    let value = args.getInt(offset + channel)
    if value notin 0..255:
      raise newException(GameError, "RGBA channels must be between 0 and 255")
    result[channel] = cint(value)

proc visibleLog(message: string): string =
  if message.len > 8192:
    raise newException(GameError, "neomink.log accepts up to 8192 bytes")
  for ch in message:
    if ch < ' ' or ch == '\x7f':
      result.add("\\x" & toHex(ord(ch), 2))
    else:
      result.add(ch)

proc newSession*(project: Project): Session =
  Session(width: project.width, height: project.height, root: project.root,
          applicationId: project.applicationId, stateId: project.stateId,
          windowConfig: project, persistentState: project.stateId.len != 0)

proc setTitle*(session: Session; title: string) =
  session.requirePhase("mink.setTitle", {configuring})
  session.windowConfig.title = title

proc setWindowSize*(session: Session; width, height: int) =
  session.requirePhase("mink.setWindowSize", {configuring})
  session.windowConfig.width = width
  session.windowConfig.height = height

proc setResizable*(session: Session; enabled: bool) =
  session.requirePhase("mink.setResizable", {configuring})
  session.windowConfig.resizable = enabled

proc setApplicationId*(session: Session; id: string) =
  session.requirePhase("mink.setApplicationId", {configuring})
  try:
    validateProjectId(id, "Invalid application ID")
  except ProjectError as error:
    raise newException(GameError, error.msg, error)
  session.windowConfig.applicationId = id

proc setPersistentState*(session: Session; enabled: bool) =
  session.requirePhase("mink.setPersistentState", {configuring})
  session.persistentState = enabled

proc finishConfiguration*(session: Session): Project =
  result = session.windowConfig
  try:
    result.validateWindow()
  except ProjectError as error:
    raise newException(GameError, error.msg, error)
  if not session.persistentState:
    result.stateId = ""
  elif result.applicationId.len > 0:
    result.stateId = result.applicationId
  elif result.stateId.len == 0:
    raise newException(GameError, "Persistent state needs an explicit project ID")
  session.width = result.width
  session.height = result.height
  session.applicationId = result.applicationId
  session.stateId = result.stateId

proc log*(session: Session; args: VmArgs) =
  if session.phase == configuring:
    raise newException(GameError, "mink.log called outside its supported phase")
  stderr.writeLine(visibleLog(args.getString(0)))

proc checkedInt*(value: float): BiggestInt =
  const upperExclusive = 9_223_372_036_854_775_808.0
  if classify(value) in {fcNan, fcInf, fcNegInf} or
      value < -upperExclusive or value >= upperExclusive:
    raise newException(GameError, "neomink.toInt received a value outside the int64 range")
  BiggestInt(value)

proc requestQuit*(session: Session) =
  session.requirePhase("neomink.quit", live)
  session.quitRequested = true

proc keyDown*(session: Session; key: string): bool =
  session.requirePhase("neomink.keyDown", live)
  let name = key.toLowerAscii()
  if not (name.len == 1 and name[0] in {'a'..'z', '0'..'9'}) and
      name notin ["backspace", "down", "enter", "escape", "left", "right", "space", "tab", "up", "home", "end", "delete", "pageup", "pagedown"]:
    raise newException(GameError, "Invalid key name")
  name in session.held

proc setTextInput*(session: Session; enabled: bool) =
  session.requirePhase("neomink.setTextInput", {loading, handlingInput, updating})
  session.display.setTextInput(enabled)

proc setTextInputArea*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.setTextInputArea", {loading, handlingInput, updating})
  let
    x = args.getInt(0)
    y = args.getInt(1)
    w = args.getInt(2)
    h = args.getInt(3)
    cursor = args.getInt(4)
  if x < 0 or x >= session.width or y < 0 or y >= session.height or
      w < 1 or w > session.width - x or h < 1 or h > session.height - y or
      cursor < 0 or cursor > w:
    raise newException(GameError, "Text input area or cursor is outside the window")
  session.display.setTextInputArea(cint(x), cint(y), cint(w), cint(h), cint(cursor))

proc readText*(session: Session; path: string): string =
  session.requirePhase("neomink.readText", live)
  try:
    readTextAsset(session.root, path)
  except AssetError as err:
    raise newException(GameError, err.msg, err)

proc readBytes*(session: Session; path: string): string =
  session.requirePhase("mink.readBytes", live)
  try:
    readBinaryAsset(session.root, path)
  except AssetError as err:
    raise newException(GameError, err.msg, err)

proc loadJson*(session: Session; path: string): int =
  session.requirePhase("mink.loadJson", {loading, updating})
  try:
    session.jsonStore.loadDocument(session.root, path)
  except AssetError, JsonAssetError:
    raise newException(GameError, getCurrentExceptionMsg())

proc freeJson*(session: Session; id: int) =
  session.requirePhase("mink.freeJson", {loading, updating, shuttingDown})
  try:
    session.jsonStore.freeDocument(id)
  except JsonAssetError:
    raise newException(GameError, getCurrentExceptionMsg())

proc lookupJson*(session: Session; id: int; pointer: string): JsonNode =
  session.requirePhase("JSON query", live)
  try:
    session.jsonStore.resolve(id, pointer)
  except JsonAssetError:
    raise newException(GameError, getCurrentExceptionMsg())

proc clear*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.clear", {drawing})
  session.display.clear(color(args, 0))

proc rectangle(args: VmArgs; offset: int): array[4, cfloat] =
  for index in 0..3:
    let value = args.getFloat(index + offset)
    if classify(value) in {fcNan, fcInf, fcNegInf} or abs(value) > 1_048_576.0 or
        (index >= 2 and value < 0):
      raise newException(GameError, "Invalid rectangle")
    result[index] = cfloat(value)

proc fillRect*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.fillRect", {drawing})
  let rect = rectangle(args, 0)
  let rgba = color(args, 4)
  if rect[2] != 0 and rect[3] != 0:
    session.display.fill(rect, rgba)

proc strokeLine*(session: Session; args: VmArgs) =
  session.requirePhase("mink.strokeLine", {drawing})
  var coords: array[4, float]
  for index in 0..3:
    let value = args.getFloat(index)
    if classify(value) in {fcNan, fcInf, fcNegInf} or abs(value) > 1_048_576.0:
      raise newException(GameError, "Invalid line coordinate")
    coords[index] = value
  let width = args.getFloat(4)
  if classify(width) in {fcNan, fcInf, fcNegInf} or width < 0 or width > 4096:
    raise newException(GameError, "Invalid line width")
  let rgba = color(args, 5)
  if width > 0:
    session.display.strokeLine(coords[0], coords[1], coords[2], coords[3], width, rgba)

proc setSmoothGraphics*(session: Session; enabled: bool) =
  session.requirePhase("mink.setSmoothGraphics", {loading, updating, handlingInput})
  session.display.setSmoothing(enabled)

proc smoothGraphicsActive*(session: Session): bool =
  session.requirePhase("mink.smoothGraphicsActive", live)
  session.display.smoothingActive()

proc fillCircle*(session: Session; args: VmArgs) =
  session.requirePhase("mink.fillCircle", {drawing})
  let x = args.getFloat(0)
  let y = args.getFloat(1)
  let radius = args.getFloat(2)
  if classify(x) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576 or
      classify(y) in {fcNan, fcInf, fcNegInf} or abs(y) > 1_048_576 or
      classify(radius) in {fcNan, fcInf, fcNegInf} or radius < 0 or radius > 4096:
    raise newException(GameError, "Invalid circle")
  let rgba = color(args, 3)
  if radius > 0: session.display.fillCircle(x, y, radius, rgba)

proc checkTextureCount(session: Session) =
  if session.textures.len >= 256 or session.nextTexture == high(int):
    raise newException(GameError, "Texture count limit reached")

proc textureCost(session: Session; width, height: int): int =
  result = width * height * 4
  if session.textureBytes + result > 128 * 1024 * 1024:
    raise newException(GameError, "Texture memory limit reached")

proc addTexture(session: Session; image: Bitmap): int =
  let bytes = session.textureCost(image.width, image.height)
  let native = session.display.uploadTexture(image.width, image.height, image.pixels, image.hasAlpha)
  inc session.nextTexture
  result = session.nextTexture
  session.textures[result] = TextureEntry(native: native, width: image.width, height: image.height, bytes: bytes)
  session.textureBytes += bytes

proc loadTexture*(session: Session; path: string): int =
  session.requirePhase("neomink.loadTexture", {loading, updating})
  session.checkTextureCount()
  try:
    session.addTexture(decodeImage(readAsset(session.root, path, 64 * 1024 * 1024 + 54)))
  except AssetError as err:
    raise newException(GameError, err.msg, err)
  except ImageError as err:
    raise newException(GameError, err.msg, err)

proc loadSvgTexture*(session: Session; path: string; width, height: int): int =
  session.requirePhase("mink.loadSvgTexture", {loading, updating})
  session.checkTextureCount()
  if width notin 1..4096 or height notin 1..4096:
    raise newException(GameError, "SVG dimensions must be between 1 and 4096")
  discard session.textureCost(width, height)
  try:
    let svg = readTextAsset(session.root, path, 256 * 1024)
    session.addTexture(rasterizeSvg(svg, width, height))
  except AssetError, ImageError:
    raise newException(GameError, getCurrentExceptionMsg())

proc findTexture(session: Session; handle: int): TextureEntry =
  if not session.textures.hasKey(handle):
    raise newException(GameError, "Invalid or freed texture")
  session.textures[handle]

proc setTextureFilter*(session: Session; handle: int; linear: bool) =
  session.requirePhase("mink.setTextureFilter", {loading, updating})
  session.findTexture(handle).native.setTextureFilter(linear)

proc textureWidth*(session: Session; handle: int): int =
  session.requirePhase("neomink.textureWidth", live)
  session.findTexture(handle).width

proc textureHeight*(session: Session; handle: int): int =
  session.requirePhase("neomink.textureHeight", live)
  session.findTexture(handle).height

proc freeTexture*(session: Session; handle: int) =
  session.requirePhase("neomink.freeTexture", {loading, updating, shuttingDown})
  let entry = session.findTexture(handle)
  entry.native.destroy()
  session.textures.del(handle)
  session.textureBytes -= entry.bytes

proc clearTextures*(session: Session) =
  for entry in session.textures.values:
    entry.native.destroy()
  session.textures.clear()
  session.textureBytes = 0

proc drawTexture*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.drawTexture", {drawing})
  let entry = session.findTexture(int(args.getInt(0)))
  let rect = rectangle(args, 1)
  if rect[2] != 0 and rect[3] != 0:
    session.display.drawTexture(entry.native, rect)

proc drawTextureRegion*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.drawTextureRegion", {drawing})
  let entry = session.findTexture(int(args.getInt(0)))
  let sx = args.getInt(1)
  let sy = args.getInt(2)
  let sw = args.getInt(3)
  let sh = args.getInt(4)
  if sw < 1 or sw > entry.width or sh < 1 or sh > entry.height or
      sx < 0 or sy < 0 or sx > entry.width - sw or sy > entry.height - sh:
    raise newException(GameError, "Texture region is out of bounds")
  let rect = rectangle(args, 5)
  if rect[2] != 0 and rect[3] != 0:
    var source = [cfloat(sx), cfloat(sy), cfloat(sw), cfloat(sh)]
    session.display.drawTexture(entry.native, rect, addr source[0])

proc mousePointer*(session: Session): tuple[inside: bool, x, y: float] =
  session.requirePhase("Puntero", live)
  session.display.pointer()

proc mouseWheelX*(session: Session): float =
  session.requirePhase("neomink.mouseWheelX", {updating, drawing})
  float(session.display.wheelX())

proc mouseWheelY*(session: Session): float =
  session.requirePhase("neomink.mouseWheelY", {updating, drawing})
  float(session.display.wheelY())

proc mouseButtonState*(session: Session; name: string; state: MouseState): bool =
  session.requirePhase("Mouse button", live)
  let button = case name.toLowerAscii()
    of "left": 0
    of "middle": 1
    of "right": 2
    else: raise newException(GameError, "Invalid mouse button")
  session.display.mouseButton(state, button)

proc application*(session: Session): bool =
  session.applicationId.len != 0

proc needPersistentState(session: Session) =
  if session.stateId.len == 0:
    raise newException(GameError, "Persistent state requires an app project or persistentState: true")

proc loadState*(session: Session): string =
  session.requirePhase("neomink.loadState", {loading, updating})
  session.needPersistentState()
  try:
    state.loadState(session.stateId)
  except StateError as err:
    raise newException(GameError, err.msg, err)

proc saveState*(session: Session; text: string) =
  session.requirePhase("neomink.saveState", {loading, updating, shuttingDown})
  session.needPersistentState()
  try:
    state.saveState(session.stateId, text)
  except StateError as err:
    raise newException(GameError, err.msg, err)

const textFileLimit = 64 * 1024

type FileChoice = tuple[status: char, path: string]

proc nativeTextPath(save: bool): FileChoice =
  # A separate native process owns the portal or fallback prompt's SDL state.
  let mode = if save: "save-text" else: "open-text"
  let picker = startProcess(getAppFilename(), args = ["--choose-path", mode], options = {})
  defer: picker.close()
  let selection = picker.outputStream.readAll()
  if picker.waitForExit() != 0: return ('2', "")
  if selection.len == 0: return ('1', "")
  if not selection.isAbsolute or '\0' in selection: return ('2', "")
  ('0', selection)

proc chooseTextPath(save: bool): FileChoice =
  let zenity = findExe("zenity")
  if zenity.len == 0: return nativeTextPath(save)
  let args = if save:
               @["--file-selection", "--save", "--title=Export text file", "--filename=note.txt"]
             else:
               @["--file-selection", "--title=Open text file"]
  let picker = try:
                 startProcess(zenity, args = args, options = {})
               except OSError:
                 return nativeTextPath(save)
  defer: picker.close()
  let selection = picker.outputStream.readAll()
  case picker.waitForExit()
  of 1: return ('1', "")
  of 0: discard
  else: return ('2', "")
  if selection.len < 2 or selection[^1] != '\n': return ('2', "")
  let path = selection[0..^2]
  if not path.isAbsolute or '\0' in path: return ('2', "")
  ('0', path)

proc openTextDialog*(session: Session): string =
  session.requirePhase("neomink.openTextDialog", {updating})
  if not session.application(): return "2"
  try:
    let choice = chooseTextPath(save = false)
    if choice.status != '0': return $choice.status
    let path = choice.path
    let fd = posix.open(path.cstring, O_RDONLY or O_NONBLOCK)
    if fd < 0: return "2"
    defer: discard posix.close(fd)
    var info: Stat
    if fstat(fd, info) != 0 or not S_ISREG(info.st_mode) or info.st_size > textFileLimit:
      return "2"
    result = "0"
    var buffer: array[4096, char]
    while true:
      let count = posix.read(fd, addr buffer[0], buffer.len)
      if count == 0: break
      if count < 0:
        if osLastError() == OSErrorCode(EINTR): continue
        return "2"
      if result.len - 1 + count > textFileLimit: return "2"
      let offset = result.len
      result.setLen(offset + count)
      copyMem(addr result[offset], addr buffer[0], count)
    if '\0' in result or validateUtf8(result) != -1: return "2"
    if result.startsWith("0\xEF\xBB\xBF"):
      result = "0" & result[4..<result.len]
  except CatchableError:
    result = "2"

proc saveTextDialog*(session: Session; text: string): int =
  session.requirePhase("neomink.saveTextDialog", {updating})
  if not session.application() or text.len > textFileLimit or '\0' in text or validateUtf8(text) != -1:
    return 2
  try:
    let choice = chooseTextPath(save = true)
    case choice.status
    of '1': return 1
    of '0': discard
    else: return 2

    let (file, temporaryPath) = createTempFile(".neomink-", ".tmp", choice.path.parentDir)
    defer: discard tryRemoveFile(temporaryPath)
    try:
      file.write(text)
      file.flushFile()
      if fsync(cint(file.getFileHandle())) != 0: return 2
    finally:
      file.close()

    if posix.link(temporaryPath.cstring, choice.path.cstring) == 0:
      return 0
    if osLastError() == OSErrorCode(EEXIST):
      return 3
    return 2
  except CatchableError:
    return 2

const clipboardLimit = 64 * 1024

proc clipboardText*(session: Session): string =
  session.requirePhase("neomink.clipboardText", {handlingInput})
  result = display.clipboardText(clipboardLimit)
  if validateUtf8(result) != -1:
    result = ""

proc setClipboardText*(session: Session; text: string): bool =
  session.requirePhase("neomink.setClipboardText", {handlingInput})
  if text.len > clipboardLimit or '\0' in text or validateUtf8(text) != -1:
    return false
  display.setClipboardText(text)

proc modifierDown*(session: Session; name: string): bool =
  session.requirePhase("neomink.modifierDown", live)
  let mask = case name.toLowerAscii()
    of "shift": 1.cuint
    of "ctrl": 2.cuint
    of "alt": 4.cuint
    else: raise newException(GameError, "Invalid keyboard modifier")
  (session.display.modifiers() and mask) != 0

proc checkLine(text: string) =
  if text.len > 2048 or validateUtf8(text) != -1 or text.find({'\0'..'\31', '\127'}) >= 0:
    raise newException(GameError, "Expected a UTF-8 line without control characters, up to 2048 bytes")

proc textCursorX*(session: Session; args: VmArgs): float =
  session.requirePhase("neomink.textCursorX", live)
  let text = args.getString(0)
  let index = args.getInt(1)
  let scale = args.getInt(2)
  checkLine(text)
  if scale notin 1..8 or index < 0 or index > text.len or
      (index < text.len and (ord(text[int(index)]) and 192) == 128):
    raise newException(GameError, "Invalid UTF-8 index or scale")
  display.textCursorX(text, int(scale), int(index))

proc textIndexAt*(session: Session; args: VmArgs): int =
  session.requirePhase("neomink.textIndexAt", live)
  let text = args.getString(0)
  let x = args.getFloat(1)
  let scale = args.getInt(2)
  checkLine(text)
  if scale notin 1..8 or classify(x) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576.0:
    raise newException(GameError, "Invalid text position or scale")
  display.textIndexAt(text, int(scale), x)

proc setDrawClip*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.setDrawClip", {drawing})
  let
    x = args.getInt(0)
    y = args.getInt(1)
    w = args.getInt(2)
    h = args.getInt(3)
  if x < 0 or x >= session.width or y < 0 or y >= session.height or
      w < 1 or w > session.width - x or h < 1 or h > session.height - y:
    raise newException(GameError, "Drawing clip is outside the window")
  session.display.setClip(int(x), int(y), int(w), int(h))

proc resetDrawClip*(session: Session) =
  session.requirePhase("neomink.resetDrawClip", {drawing})
  session.display.resetClip()

proc drawText*(session: Session; args: VmArgs) =
  session.requirePhase("neomink.drawText", {drawing})
  let text = args.getString(0)
  let x = args.getFloat(1)
  let y = args.getFloat(2)
  let scale = args.getInt(3)
  if scale notin 1..8 or classify(x) in {fcNan, fcInf, fcNegInf} or
      classify(y) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576.0 or abs(y) > 1_048_576.0:
    raise newException(GameError, "Invalid text position or scale")
  checkLine(text)
  let rgba = color(args, 4)
  if text.len > 0:
    session.display.drawText(text, x, y, int(scale), rgba)

proc loadFont*(session: Session; path: string): int =
  session.requirePhase("mink.loadFont", {loading, updating})
  if path.splitFile.ext.toLowerAscii() notin [".ttf", ".otf"] or session.fonts.len >= 8:
    raise newException(GameError, "Choose a TTF or OTF asset. Up to eight project fonts can be loaded.")
  try:
    const fontLimit = 4 * 1024 * 1024
    let data = readAsset(session.root, path, fontLimit)
    if data.len < 12 or data[0..<4] notin ["OTTO", "\x00\x01\x00\x00"]:
      raise newException(GameError, "Invalid single-face TTF or OTF font.")
    let (file, snapshot) = createTempFile("neomink-font-", path.splitFile.ext)
    var installed = false
    defer:
      if not installed: discard tryRemoveFile(snapshot)
    try:
      file.write(data)
    finally:
      file.close()
    let bundled = getAppDir() / "fonts" / "DejaVuSans.ttf"
    let fallback = if fileExists(bundled): bundled else: ""
    let face = loadNativeFont(snapshot.cstring, fallback.cstring)
    if face == nil:
      raise newException(GameError, "Could not load single-face project font.")
    inc session.nextFont
    session.fonts[session.nextFont] = ProjectFont(native: face, path: snapshot)
    installed = true
    session.nextFont
  except AssetError, IOError, OSError:
    raise newException(GameError, getCurrentExceptionMsg())

proc fontEntry(session: Session; id: int): ProjectFont =
  if id notin session.fonts: raise newException(GameError, "Invalid or released font handle.")
  session.fonts[id]

proc freeFont*(session: Session; id: int) =
  session.requirePhase("mink.freeFont", {loading, updating, shuttingDown})
  let entry = session.fontEntry(id)
  session.display.destroyFont(entry.native)
  session.fonts.del(id)
  discard tryRemoveFile(entry.path)

proc clearFonts*(session: Session) =
  for entry in session.fonts.values:
    session.display.destroyFont(entry.native)
    discard tryRemoveFile(entry.path)
  session.fonts.clear()

proc measureFont*(session: Session; args: VmArgs): float =
  session.requirePhase("mink.measureFont", live)
  let face = session.fontEntry(int(args.getInt(0))).native
  let content = args.getString(1)
  let pixels = args.getInt(2)
  checkLine(content)
  if pixels notin 8..96:
    raise newException(GameError, "The font size must be between 8 and 96 pixels.")
  try:
    face.fontWidth(content, int(pixels))
  except DisplayError as err:
    raise newException(GameError, err.msg)

proc drawFont*(session: Session; args: VmArgs) =
  session.requirePhase("mink.drawFont", {drawing})
  let face = session.fontEntry(int(args.getInt(0))).native
  let content = args.getString(1)
  let x = args.getFloat(2)
  let y = args.getFloat(3)
  let pixels = args.getInt(4)
  if pixels notin 8..96 or classify(x) in {fcNan, fcInf, fcNegInf} or
      classify(y) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576.0 or abs(y) > 1_048_576.0:
    raise newException(GameError, "Invalid project-font size or draw position.")
  checkLine(content)
  let rgba = color(args, 5)
  if content.len > 0:
    try:
      session.display.drawFont(face, content, x, y, int(pixels), rgba)
    except DisplayError as err:
      raise newException(GameError, err.msg)

proc loadSound*(session: Session; path: string): int =
  session.requirePhase("neomink.loadSound", {loading, updating})
  try:
    let clip = decodeSound(readAsset(session.root, path, encodedSoundLimit), path)
    result = session.audioState.addSound(clip)
  except AssetError, AudioError:
    raise newException(GameError, getCurrentExceptionMsg())

proc freeSound*(session: Session; id: int) =
  session.requirePhase("neomink.freeSound", {loading, updating, shuttingDown})
  try:
    session.audioState.removeSound(id)
  except AudioError:
    raise newException(GameError, getCurrentExceptionMsg())

proc checkVolume(volume: float) =
  if classify(volume) in {fcNan, fcInf, fcNegInf} or volume < 0.0 or volume > 1.0:
    raise newException(GameError, "Sound volume must be between 0 and 1")

proc playSound*(session: Session; id: int; volume: float): int =
  session.requirePhase("neomink.playSound", {loading, handlingInput, updating})
  checkVolume(volume)
  try:
    result = session.audioState.playSound(id, volume)
  except AudioError:
    raise newException(GameError, getCurrentExceptionMsg())

proc stopVoice*(session: Session; id: int) =
  session.requirePhase("neomink.stopVoice", {loading, handlingInput, updating, shuttingDown})
  session.audioState.stopVoice(id)

proc voicePlaying*(session: Session; id: int): bool =
  session.requirePhase("neomink.voicePlaying", live + {shuttingDown})
  session.audioState.voicePlaying(id)

proc setVoiceVolume*(session: Session; id: int; volume: float): bool =
  session.requirePhase("neomink.setVoiceVolume", {loading, handlingInput, updating})
  checkVolume(volume)
  session.audioState.setVoiceVolume(id, volume)

proc voicePaused*(session: Session; id: int): bool =
  session.requirePhase("mink.voicePaused", live + {shuttingDown})
  session.audioState.voicePaused(id)

proc setVoicePaused*(session: Session; id: int; paused: bool): bool =
  let operation = if paused: "mink.pauseVoice" else: "mink.resumeVoice"
  session.requirePhase(operation, {loading, handlingInput, updating})
  session.audioState.setVoicePaused(id, paused)

proc collectAudio*(session: Session) =
  session.audioState.collectVoices()

proc clearAudio*(session: Session) =
  session.audioState.closeAudio()

proc startGamepads*(session: Session) =
  session.pads = openGamepads()

proc clearGamepads*(session: Session) =
  closeGamepads(session.pads)
  session.pads = nil

proc pollGamepads*(session: Session; focused: bool) =
  sampleGamepads(session.pads, focused)

proc requireGamepadSlot(session: Session; slot: int) =
  session.requirePhase("Gamepad input", {updating, drawing})
  if slot notin 1..gamepadSlots:
    raise newException(GameError, "Gamepad slot must be between 1 and 4")

proc gamepadConnected*(session: Session; slot: int): bool =
  session.requireGamepadSlot(slot)
  session.pads.connected(slot)

proc gamepadButton*(session: Session; name: string; slot: int; mode: PadButtonMode): bool =
  session.requireGamepadSlot(slot)
  try:
    session.pads.buttonState(slot, name, mode)
  except ValueError as err:
    raise newException(GameError, err.msg, err)

proc gamepadAxis*(session: Session; name: string; slot: int): float =
  session.requireGamepadSlot(slot)
  try:
    session.pads.axisValue(slot, name)
  except ValueError as err:
    raise newException(GameError, err.msg, err)
