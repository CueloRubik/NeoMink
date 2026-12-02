import std/[math, strutils]
import compiler/[vm, vmdef]
import ../platform/display
import ../project/[assets, config]

type
  GameError* = object of CatchableError
  Phase* = enum
    preparing, loading, handlingInput, updating, drawing, shuttingDown
  Session* = ref object
    display*: ptr Display
    phase*: Phase
    quitRequested*: bool
    width*, height*: int
    root: string
    held*: seq[string]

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
  Session(width: project.width, height: project.height, root: project.root)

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
      name notin ["backspace", "down", "enter", "escape", "left", "right", "space", "tab", "up"]:
    raise newException(GameError, "Nombre de tecla inválido")
  name in session.held

proc readText*(session: Session; path: string): string =
  session.requirePhase("neoferret.readText", live)
  try:
    readTextAsset(session.root, path)
  except AssetError as err:
    raise newException(GameError, err.msg, err)

proc clear*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.clear", {drawing})
  session.display.clear(color(args, 0))

proc fillRect*(session: Session; args: VmArgs) =
  session.requirePhase("neoferret.fillRect", {drawing})
  var rect: array[4, cfloat]
  for index in 0..3:
    let value = args.getFloat(index)
    if classify(value) in {fcNan, fcInf, fcNegInf} or abs(value) > 1_048_576.0 or
        (index >= 2 and value < 0):
      raise newException(GameError, "Rectángulo inválido")
    rect[index] = cfloat(value)
  let rgba = color(args, 4)
  if rect[2] != 0 and rect[3] != 0:
    session.display.fill(rect, rgba)
