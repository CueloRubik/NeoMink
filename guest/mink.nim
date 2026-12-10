proc setTitle*(title: string) = discard
proc setWindowSize*(width, height: int) = discard
proc setResizable*(enabled: bool) = discard
proc setApplicationId*(id: string) = discard
proc setPersistentState*(enabled: bool) = discard
proc log*(message: string) = discard
proc quit*() = discard
proc width*(): int = discard
proc height*(): int = discard
proc keyDown*(key: string): bool = discard
proc gamepadConnected*(slot = 1): bool = discard
proc gamepadDown*(button: string; slot = 1): bool = discard
proc gamepadPressed*(button: string; slot = 1): bool = discard
proc gamepadReleased*(button: string; slot = 1): bool = discard
proc gamepadAxis*(axis: string; slot = 1): float = discard
proc len*(text: string): int = discard
proc toFloat*(value: int): float = discard
proc toInt*(value: float): int = discard
proc clear*(r, g, b, a: int) = discard
proc fillRect*(x, y, w, h: float; r, g, b, a: int) = discard
proc setSmoothGraphics*(enabled: bool) = discard
proc smoothGraphicsActive*(): bool = discard
proc fillCircle*(x, y, radius: float; r, g, b, a: int) = discard
proc strokeLine*(x, y, x2, y2, width: float; r, g, b, a: int) = discard
proc readText*(path: string): string = discard
proc readBytes*(path: string): string = discard

type
  JsonDocument* = distinct int
  JsonValueKind* = enum
    jsonMissing, jsonNull, jsonBoolean, jsonInteger, jsonNumber, jsonText, jsonArray, jsonObject

const noJsonDocument* = JsonDocument(0)

proc `==`*(a, b: JsonDocument): bool {.borrow.}
proc loadJson*(path: string): JsonDocument = discard
proc freeJson*(document: JsonDocument) = discard
proc jsonKindRaw(document: JsonDocument; pointer: string): int = discard
proc jsonKind*(document: JsonDocument; pointer = ""): JsonValueKind =
  JsonValueKind(jsonKindRaw(document, pointer))
proc jsonSize*(document: JsonDocument; pointer = ""): int = discard
proc jsonString*(document: JsonDocument; pointer: string; fallback = ""): string = discard
proc jsonInt*(document: JsonDocument; pointer: string; fallback = 0): int = discard
proc jsonFloat*(document: JsonDocument; pointer: string; fallback = 0.0): float = discard
proc jsonBool*(document: JsonDocument; pointer: string; fallback = false): bool = discard

type
  Sound* = distinct int
  Voice* = distinct int

const
  noSound* = Sound(0)
  noVoice* = Voice(0)

proc `==`*(a, b: Sound): bool {.borrow.}
proc `==`*(a, b: Voice): bool {.borrow.}
proc loadSound*(path: string): Sound = discard
proc freeSound*(sound: Sound) = discard
proc playSound*(sound: Sound; volume = 1.0): Voice = discard
proc pauseVoice*(voice: Voice): bool = discard
proc resumeVoice*(voice: Voice): bool = discard
proc voicePaused*(voice: Voice): bool = discard
proc stopVoice*(voice: Voice) = discard
proc voicePlaying*(voice: Voice): bool = discard
proc setVoiceVolume*(voice: Voice; volume: float): bool = discard

type Texture* = distinct int
const noTexture* = Texture(0)
proc `==`*(a, b: Texture): bool {.borrow.}
proc loadTexture*(path: string): Texture = discard
proc loadSvgTexture*(path: string; width, height: int): Texture = discard
proc setTextureFilter*(texture: Texture; linear: bool) = discard
proc freeTexture*(texture: Texture) = discard
proc textureWidth*(texture: Texture): int = discard
proc textureHeight*(texture: Texture): int = discard
proc drawTexture*(texture: Texture; x, y, w, h: float) = discard
proc drawTextureRegion*(texture: Texture; sx, sy, sw, sh: int;
                        x, y, w, h: float) = discard

proc mouseInside*(): bool = discard
proc mouseX*(): float = discard
proc mouseY*(): float = discard
proc mouseWheelX*(): float = discard
proc mouseWheelY*(): float = discard
proc mouseDown*(button: string): bool = discard
proc mousePressed*(button: string): bool = discard
proc mouseReleased*(button: string): bool = discard

proc isApplication*(): bool = discard
proc loadState*(): string = discard
proc saveState*(text: string) = discard
proc drawText*(text: string; x, y: float; scale, r, g, b, a: int) = discard

type Font* = distinct int
const noFont* = Font(0)
proc `==`*(a, b: Font): bool {.borrow.}
proc loadFont*(path: string): Font = discard
proc freeFont*(font: Font) = discard
proc measureFont*(font: Font; text: string; pixels: int): float = discard
proc drawFont*(font: Font; text: string; x, y: float; pixels, r, g, b, a: int) = discard

proc setTextInput*(enabled: bool) = discard
proc setTextInputArea*(x, y, w, h, cursor: int) = discard

proc modifierDown*(name: string): bool = discard
proc textCursorX*(text: string; index, scale: int): float = discard
proc textIndexAt*(text: string; x: float; scale: int): int = discard
proc setDrawClip*(x, y, w, h: int) = discard
proc resetDrawClip*() = discard

proc clipboardText*(): string = discard
proc setClipboardText*(text: string): bool = discard

type
  TextDialogStatus* = enum
    textOpened, textCancelled, textUnavailable
  TextDialogResult* = object
    status*: TextDialogStatus
    text*: string

proc openTextDialogRaw(): string = discard

proc openTextDialog*(): TextDialogResult =
  let payload = openTextDialogRaw()
  if system.len(payload) == 0:
    return TextDialogResult(status: textUnavailable)
  case payload[0]
  of '0': TextDialogResult(status: textOpened, text: payload[1..<system.len(payload)])
  of '1': TextDialogResult(status: textCancelled)
  else: TextDialogResult(status: textUnavailable)

type TextSaveStatus* = enum
  textSaved, textSaveCancelled, textSaveUnavailable, textDestinationExists

proc saveTextDialogRaw(text: string): int = discard

proc saveTextDialog*(text: string): TextSaveStatus =
  case saveTextDialogRaw(text)
  of 0: textSaved
  of 1: textSaveCancelled
  of 3: textDestinationExists
  else: textSaveUnavailable
