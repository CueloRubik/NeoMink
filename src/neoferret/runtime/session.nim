import std/[math, strutils, tables, unicode]
import compiler/[vm, vmdef]
import ../platform/display
import ../project/[assets, bmp, config, state]

type
  GameError* = object of CatchableError
  Phase* = enum
    preparing, loading, handlingInput, updating, drawing, shuttingDown
  TextureEntry = object
    native: ptr NativeTexture
    width, height, bytes: int
  Session* = ref object
    display*: ptr Display
    phase*: Phase
    quitRequested*: bool
    width*, height*: int
    root, applicationId: string
    held*: seq[string]
    textures: Table[int, TextureEntry]
    nextTexture, textureBytes: int

const live = {loading, handlingInput, updating, drawing}

proc requirePhase(session: Session; operation: string; phases: set[Phase]) =
  if session.phase notin phases:
    raise newException(GameError, operation & " fuera de la fase admitida")

proc color(args: VmArgs; offset: int): Rgba =
  for channel in 0..3:
    let value = args.getInt(offset + channel)
    if value notin 0..255:
      raise newException(GameError, "Los canales RGBA deben estar entre 0 y 255")
    result[channel] = cint(value)

proc visibleLog(message: string): string =
  if message.len > 8192:
    raise newException(GameError, "neoferret.log acepta hasta 8192 bytes")
  for ch in message:
    if ch < ' ' or ch == '\x7f':
      result.add("\\x" & toHex(ord(ch), 2))
    else:
      result.add(ch)

proc newSession*(project: Project): Session =
  Session(width: project.width, height: project.height, root: project.root, applicationId: project.applicationId)

proc log*(args: VmArgs) =
  stderr.writeLine(visibleLog(args.getString(0)))

proc checkedInt*(value: float): BiggestInt =
  const upperExclusive = 9_223_372_036_854_775_808.0
  if classify(value) in {fcNan, fcInf, fcNegInf} or
      value < -upperExclusive or value >= upperExclusive:
    raise newException(GameError, "neoferret.toInt recibió un valor fuera del rango de int64")
  BiggestInt(value)

proc requestQuit*(session: Session) =
  session.requirePhase("neoferret.quit", live)
  session.quitRequested = true

proc keyDown*(session: Session; key: string): bool =
  session.requirePhase("neoferret.keyDown", live)
  let name = key.toLowerAscii()
  if not (name.len == 1 and name[0] in {'a'..'z', '0'..'9'}) and
      name notin ["backspace", "down", "enter", "escape", "left", "right", "space", "tab", "up", "home", "end", "delete"]:
    raise newException(GameError, "Nombre de tecla inválido")
  name in session.held

proc setTextInput*(session: Session; enabled: bool) =
  session.requirePhase("neoferret.setTextInput", {loading, handlingInput, updating})
  session.display.setTextInput(enabled)

proc setTextInputArea*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.setTextInputArea", {loading, handlingInput, updating})
  let
    x = args.getInt(0)
    y = args.getInt(1)
    w = args.getInt(2)
    h = args.getInt(3)
    cursor = args.getInt(4)
  if x < 0 or x >= session.width or y < 0 or y >= session.height or
      w < 1 or w > session.width - x or h < 1 or h > session.height - y or
      cursor < 0 or cursor > w:
    raise newException(GameError, "Área de texto o posición del cursor fuera de la ventana")
  session.display.setTextInputArea(cint(x), cint(y), cint(w), cint(h), cint(cursor))

proc readText*(session: Session; path: string): string =
  session.requirePhase("neoferret.readText", live)
  try:
    readTextAsset(session.root, path)
  except AssetError as err:
    raise newException(GameError, err.msg, err)

proc clear*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.clear", {drawing})
  session.display.clear(color(args, 0))

proc rectangle(args: VmArgs; offset: int): array[4, cfloat] =
  for index in 0..3:
    let value = args.getFloat(index + offset)
    if classify(value) in {fcNan, fcInf, fcNegInf} or abs(value) > 1_048_576.0 or
        (index >= 2 and value < 0):
      raise newException(GameError, "Rectángulo inválido")
    result[index] = cfloat(value)

proc fillRect*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.fillRect", {drawing})
  let rect = rectangle(args, 0)
  let rgba = color(args, 4)
  if rect[2] != 0 and rect[3] != 0:
    session.display.fill(rect, rgba)

proc loadTexture*(session: Session; path: string): int =
  session.requirePhase("neoferret.loadTexture", {loading, updating})
  if session.textures.len >= 256 or session.nextTexture == high(int):
    raise newException(GameError, "Se alcanzó el límite de texturas")
  var image: Bitmap
  try:
    image = decodeBmp(readAsset(session.root, path, 64 * 1024 * 1024 + 54))
  except AssetError as err:
    raise newException(GameError, err.msg, err)
  except ImageError as err:
    raise newException(GameError, err.msg, err)
  let bytes = image.width * image.height * 4
  if session.textureBytes + bytes > 128 * 1024 * 1024:
    raise newException(GameError, "Se alcanzó el límite de memoria de texturas")
  let native = session.display.uploadTexture(image.width, image.height, image.pixels)
  inc session.nextTexture
  result = session.nextTexture
  session.textures[result] = TextureEntry(native: native, width: image.width, height: image.height, bytes: bytes)
  session.textureBytes += bytes

proc findTexture(session: Session; handle: int): TextureEntry =
  if not session.textures.hasKey(handle):
    raise newException(GameError, "Textura inválida o liberada")
  session.textures[handle]

proc textureWidth*(session: Session; handle: int): int =
  session.requirePhase("neoferret.textureWidth", live)
  session.findTexture(handle).width

proc textureHeight*(session: Session; handle: int): int =
  session.requirePhase("neoferret.textureHeight", live)
  session.findTexture(handle).height

proc freeTexture*(session: Session; handle: int) =
  session.requirePhase("neoferret.freeTexture", {loading, updating, shuttingDown})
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
  session.requirePhase("neoferret.drawTexture", {drawing})
  let entry = session.findTexture(int(args.getInt(0)))
  let rect = rectangle(args, 1)
  if rect[2] != 0 and rect[3] != 0:
    session.display.drawTexture(entry.native, rect)

proc drawTextureRegion*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.drawTextureRegion", {drawing})
  let entry = session.findTexture(int(args.getInt(0)))
  let sx = args.getInt(1)
  let sy = args.getInt(2)
  let sw = args.getInt(3)
  let sh = args.getInt(4)
  if sw < 1 or sw > entry.width or sh < 1 or sh > entry.height or
      sx < 0 or sy < 0 or sx > entry.width - sw or sy > entry.height - sh:
    raise newException(GameError, "Región de textura fuera de los límites")
  let rect = rectangle(args, 5)
  if rect[2] != 0 and rect[3] != 0:
    var source = [cfloat(sx), cfloat(sy), cfloat(sw), cfloat(sh)]
    session.display.drawTexture(entry.native, rect, addr source[0])

proc mousePointer*(session: Session): tuple[inside: bool, x, y: float] =
  session.requirePhase("Puntero", live)
  session.display.pointer()

proc mouseButtonState*(session: Session; name: string; state: MouseState): bool =
  session.requirePhase("Botón de ratón", live)
  let button = case name.toLowerAscii()
    of "left": 0
    of "middle": 1
    of "right": 2
    else: raise newException(GameError, "Botón de ratón inválido")
  session.display.mouseButton(state, button)

proc application*(session: Session): bool =
  session.applicationId.len != 0

proc needApplication(session: Session) =
  if not session.application():
    raise newException(GameError, "El estado persistente requiere un proyecto app")

proc loadState*(session: Session): string =
  session.requirePhase("neoferret.loadState", {loading, updating})
  session.needApplication()
  try:
    state.loadState(session.applicationId)
  except StateError as err:
    raise newException(GameError, err.msg, err)

proc saveState*(session: Session; text: string) =
  session.requirePhase("neoferret.saveState", {loading, updating, shuttingDown})
  session.needApplication()
  try:
    state.saveState(session.applicationId, text)
  except StateError as err:
    raise newException(GameError, err.msg, err)

proc modifierDown*(session: Session; name: string): bool =
  session.requirePhase("neoferret.modifierDown", live)
  let mask = case name.toLowerAscii()
    of "shift": 1.cuint
    of "ctrl": 2.cuint
    of "alt": 4.cuint
    else: raise newException(GameError, "Modificador de teclado inválido")
  (session.display.modifiers() and mask) != 0

proc checkLine(text: string) =
  if text.len > 2048 or validateUtf8(text) != -1 or text.find({'\0'..'\31', '\127'}) >= 0:
    raise newException(GameError, "Se requiere una línea UTF-8 sin controles, hasta 2048 bytes")

proc textCursorX*(session: Session; args: VmArgs): float =
  session.requirePhase("neoferret.textCursorX", live)
  let text = args.getString(0)
  let index = args.getInt(1)
  let scale = args.getInt(2)
  checkLine(text)
  if scale notin 1..8 or index < 0 or index > text.len or
      (index < text.len and (ord(text[int(index)]) and 192) == 128):
    raise newException(GameError, "Índice UTF-8 o escala inválida")
  display.textCursorX(text, int(scale), int(index))

proc textIndexAt*(session: Session; args: VmArgs): int =
  session.requirePhase("neoferret.textIndexAt", live)
  let text = args.getString(0)
  let x = args.getFloat(1)
  let scale = args.getInt(2)
  checkLine(text)
  if scale notin 1..8 or classify(x) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576.0:
    raise newException(GameError, "Posición o escala de texto inválida")
  display.textIndexAt(text, int(scale), x)

proc setDrawClip*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.setDrawClip", {drawing})
  let
    x = args.getInt(0)
    y = args.getInt(1)
    w = args.getInt(2)
    h = args.getInt(3)
  if x < 0 or x >= session.width or y < 0 or y >= session.height or
      w < 1 or w > session.width - x or h < 1 or h > session.height - y:
    raise newException(GameError, "Recorte de dibujo fuera de la ventana")
  session.display.setClip(int(x), int(y), int(w), int(h))

proc resetDrawClip*(session: Session) =
  session.requirePhase("neoferret.resetDrawClip", {drawing})
  session.display.resetClip()

proc drawText*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.drawText", {drawing})
  let text = args.getString(0)
  let x = args.getFloat(1)
  let y = args.getFloat(2)
  let scale = args.getInt(3)
  if scale notin 1..8 or classify(x) in {fcNan, fcInf, fcNegInf} or
      classify(y) in {fcNan, fcInf, fcNegInf} or abs(x) > 1_048_576.0 or abs(y) > 1_048_576.0:
    raise newException(GameError, "Posición o escala de texto inválida")
  checkLine(text)
  let rgba = color(args, 4)
  if text.len > 0:
    session.display.drawText(text, x, y, int(scale), rgba)
