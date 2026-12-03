import std/unicode
import neoferret

type
  Bounds* = tuple[x, y, w, h: int]
  Color* = tuple[r, g, b: int]
  Button* = object
    bounds: Bounds
    caption: string
    labelX, labelY: int
  TextField* = object
    bounds: Bounds
    value, composition: string
    cursor, anchor, limit: int
    cursorX, anchorX, scroll: float
    lastPointerX, lastPointerScroll: float
    dragging: bool

const
  plum: Color = (91, 56, 90)
  ink: Color = (48, 34, 46)
  white: Color = (255, 252, 248)
  padding = 12

proc area*(box: Bounds; color: Color) =
  neoferret.fillRect(neoferret.toFloat(box.x), neoferret.toFloat(box.y),
                    neoferret.toFloat(box.w), neoferret.toFloat(box.h),
                    color.r, color.g, color.b, 255)

proc label*(text: string; x, y, scale: int; color: Color) =
  neoferret.drawText(text, neoferret.toFloat(x), neoferret.toFloat(y), scale,
                    color.r, color.g, color.b, 255)

proc contains*(box: Bounds; x, y: float): bool =
  x >= neoferret.toFloat(box.x) and x < neoferret.toFloat(box.x + box.w) and
  y >= neoferret.toFloat(box.y) and y < neoferret.toFloat(box.y + box.h)

proc clicked*(box: Bounds): bool =
  neoferret.mousePressed("left") and box.contains(neoferret.mouseX(), neoferret.mouseY())

proc initButton*(box: Bounds; caption: string): Button =
  let width = neoferret.textCursorX(caption, system.len(caption), 1)
  Button(bounds: box, caption: caption,
         labelX: box.x + max(8, (box.w - neoferret.toInt(width)) div 2),
         labelY: box.y + (box.h - 14) div 2)

proc clicked*(button: Button): bool = button.bounds.clicked()

proc drawButton*(button: Button; focused = false; primary = false) =
  let box = button.bounds
  if focused:
    area(box, plum)
    area((box.x + 2, box.y + 2, box.w - 4, box.h - 4), white)
    if primary:
      area((box.x + 4, box.y + 4, box.w - 8, box.h - 8), plum)
  else:
    area(box, if primary: plum else: (241, 232, 239))
  label(button.caption, button.labelX, button.labelY, 1, if primary: white else: plum)

proc nextFocus*(current, count: int; backwards: bool): int =
  if count <= 0 or current < 0 or current >= count: return 0
  (current + (if backwards: count - 1 else: 1)) mod count

proc validLine(text: string; limit: int): bool =
  if system.len(text) > limit or validateUtf8(text) != -1:
    return false
  for ch in text:
    if ch < ' ' or ch == '\x7f':
      return false
  true

proc refresh(field: var TextField) =
  let usableWidth = neoferret.toFloat(field.bounds.w - padding * 2 - 2)
  field.cursorX = neoferret.textCursorX(field.value, field.cursor, 1)
  field.anchorX = if field.anchor == field.cursor: field.cursorX
                  else: neoferret.textCursorX(field.value, field.anchor, 1)
  field.scroll = max(0.0, min(field.scroll, field.cursorX))
  field.scroll = max(field.scroll, field.cursorX - usableWidth)

proc initTextField*(box: Bounds; value = ""; limit = 96): TextField =
  doAssert box.w >= 32 and box.h >= 24 and box.x >= 0 and box.y >= 0
  doAssert box.w <= neoferret.width() - box.x and box.h <= neoferret.height() - box.y
  result.bounds = box
  result.limit = min(128, max(1, limit))
  if validLine(value, result.limit):
    result.value = value
    result.cursor = system.len(value)
    result.anchor = result.cursor
  result.refresh()

proc text*(field: TextField): string = field.value
proc composing*(field: TextField): bool = system.len(field.composition) > 0

proc syncInputArea*(field: TextField) =
  let box = field.bounds
  let caret = neoferret.toInt(field.cursorX - field.scroll) + padding
  neoferret.setTextInputArea(box.x, box.y, box.w, box.h, min(box.w, max(0, caret)))

proc preview*(field: var TextField; value: string) =
  field.composition = if validLine(value, 128): value else: ""

proc endInteraction*(field: var TextField) =
  field.dragging = false
  field.composition = ""

proc previousByte(value: string; index: int): int =
  result = max(0, index - 1)
  while result > 0 and (ord(value[result]) and 192) == 128:
    dec result

proc nextByte(value: string; index: int): int =
  let size = system.len(value)
  result = min(size, index + 1)
  while result < size and (ord(value[result]) and 192) == 128:
    inc result

proc replace(field: var TextField; first, last: int; value: string): bool =
  if not validLine(value, field.limit - (system.len(field.value) - last + first)):
    return false
  let updated = field.value[0..<first] & value & field.value[last..<system.len(field.value)]
  result = updated != field.value
  field.value = updated
  field.cursor = first + system.len(value)
  field.anchor = field.cursor
  field.refresh()

proc insert*(field: var TextField; value: string): bool =
  field.composition = ""
  if system.len(value) == 0: return false
  field.replace(min(field.cursor, field.anchor), max(field.cursor, field.anchor), value)

proc editKey*(field: var TextField; key: string; shift = false; control = false): bool =
  ## Returns true when the stored text changed.
  if field.composing(): return false
  let first = min(field.cursor, field.anchor)
  let last = max(field.cursor, field.anchor)
  case key
  of "left":
    field.cursor = if not shift and first != last: first else: previousByte(field.value, field.cursor)
  of "right":
    field.cursor = if not shift and first != last: last else: nextByte(field.value, field.cursor)
  of "home":
    field.cursor = 0
  of "end":
    field.cursor = system.len(field.value)
  of "a":
    if not control: return false
    field.anchor = 0
    field.cursor = system.len(field.value)
    field.refresh()
    return false
  of "backspace":
    let start = if first != last: first else: previousByte(field.value, first)
    return field.replace(start, last, "")
  of "delete":
    let stop = if first != last: last else: nextByte(field.value, last)
    return field.replace(first, stop, "")
  else:
    return false
  if not shift: field.anchor = field.cursor
  field.refresh()

proc startPointer*(field: var TextField; x: float) =
  if field.composing(): return
  let localX = x - neoferret.toFloat(field.bounds.x + padding) + field.scroll
  field.cursor = neoferret.textIndexAt(field.value, localX, 1)
  field.anchor = field.cursor
  field.dragging = true
  field.lastPointerX = x
  field.lastPointerScroll = field.scroll
  field.refresh()

proc movePointer*(field: var TextField; x: float): bool =
  if not field.dragging or field.composing() or
      (x == field.lastPointerX and field.scroll == field.lastPointerScroll):
    return false
  field.lastPointerX = x
  field.lastPointerScroll = field.scroll
  let localX = x - neoferret.toFloat(field.bounds.x + padding) + field.scroll
  let index = neoferret.textIndexAt(field.value, localX, 1)
  if index != field.cursor:
    field.cursor = index
    field.refresh()
    return true

proc stopPointer*(field: var TextField) =
  field.dragging = false

proc drawField*(field: TextField; focused: bool) =
  let box = field.bounds
  let left = box.x + padding
  let y = box.y + (box.h - 14) div 2
  let offset = neoferret.toFloat(left) - field.scroll
  area(box, if focused: plum else: (226, 214, 217))
  area((box.x + 2, box.y + 2, box.w - 4, box.h - 4),
       if focused: (249, 239, 244) else: white)
  neoferret.setDrawClip(left, box.y + 4, box.w - padding * 2, box.h - 8)
  if focused and field.cursor != field.anchor:
    neoferret.fillRect(offset + min(field.cursorX, field.anchorX), neoferret.toFloat(y - 2),
                      abs(field.cursorX - field.anchorX), 18, 218, 188, 215, 255)
  neoferret.drawText(field.value, offset, neoferret.toFloat(y), 1, ink.r, ink.g, ink.b, 255)
  if focused:
    neoferret.fillRect(offset + field.cursorX, neoferret.toFloat(y - 2), 1, 18,
                      plum.r, plum.g, plum.b, 255)
  neoferret.resetDrawClip()

proc drawComposition*(field: TextField; x, y: int) =
  if field.composing():
    label("Componiendo: " & field.composition, x, y, 1, plum)
