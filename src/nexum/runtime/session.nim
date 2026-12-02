import std/[math, strutils]
import compiler/[vm, vmdef]
import ../platform/display
import ../project/config

type
  GameError* = object of CatchableError
  Phase* = enum
    preparing, loading, updating, drawing, shuttingDown
  Session* = ref object
    display*: ptr Display
    phase*: Phase
    quitRequested*: bool
    width*, height*: int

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
    raise newException(GameError, "nx.log acepta hasta 8192 bytes")
  for ch in message:
    if ch < ' ' or ch == '\x7f':
      result.add("\\x" & toHex(ord(ch), 2))
    else:
      result.add(ch)

proc newSession*(project: Project): Session =
  Session(width: project.width, height: project.height)

proc log*(args: VmArgs) =
  stderr.writeLine(visibleLog(args.getString(0)))

proc checkedInt*(value: float): BiggestInt =
  const upperExclusive = 9_223_372_036_854_775_808.0
  if classify(value) in {fcNan, fcInf, fcNegInf} or
      value < -upperExclusive or value >= upperExclusive:
    raise newException(GameError, "nx.toInt recibió un valor fuera del rango de int64")
  BiggestInt(value)

proc requestQuit*(session: Session) =
  session.requirePhase("nx.quit", {loading, updating, drawing})
  session.quitRequested = true

proc keyDown*(session: Session; key: string): bool =
  session.requirePhase("nx.keyDown", {loading, updating, drawing})
  if key.len == 0 or key.len > 63 or '\0' in key:
    raise newException(GameError, "Nombre de tecla inválido")
  session.display.keyDown(key)

proc clear*(session: Session; args: VmArgs) =
  session.requirePhase("nx.clear", {drawing})
  session.display.clear(color(args, 0))

proc fillRect*(session: Session; args: VmArgs) =
  session.requirePhase("nx.fillRect", {drawing})
  var rect: array[4, cfloat]
  for index in 0..3:
    let value = args.getFloat(index)
    let narrowed = cfloat(value)
    if classify(narrowed) in {fcNan, fcInf, fcNegInf} or (index >= 2 and value < 0):
      raise newException(GameError, "Rectángulo inválido")
    rect[index] = narrowed
  session.display.fill(rect, color(args, 4))
