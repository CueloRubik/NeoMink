proc log*(message: string) = discard
proc quit*() = discard
proc width*(): int = discard
proc height*(): int = discard
proc keyDown*(key: string): bool = discard
proc len*(text: string): int = discard
proc toFloat*(value: int): float = discard
proc toInt*(value: float): int = discard
proc clear*(r, g, b, a: int) = discard
proc fillRect*(x, y, w, h: float; r, g, b, a: int) = discard
proc readText*(path: string): string = discard

type Texture* = distinct int
const noTexture* = Texture(0)
proc `==`*(a, b: Texture): bool {.borrow.}
proc loadTexture*(path: string): Texture = discard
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

proc setTextInput*(enabled: bool) = discard
proc setTextInputArea*(x, y, w, h, cursor: int) = discard

proc modifierDown*(name: string): bool = discard
proc textCursorX*(text: string; index, scale: int): float = discard
proc textIndexAt*(text: string; x: float; scale: int): int = discard
proc setDrawClip*(x, y, w, h: int) = discard
proc resetDrawClip*() = discard

proc clipboardText*(): string = discard
proc setClipboardText*(text: string): bool = discard
