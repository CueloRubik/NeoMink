import std/unicode
import mink

type
  Bounds* = tuple[x, y, w, h: int]
  Color* = tuple[r, g, b: int]
  VerticalStack* = object
    bounds: Bounds
    cursor, gap: int
  Button* = object
    bounds: Bounds
    caption: string
    labelX, labelY: int
  MenuList* = object
    items: seq[Button]
    focus: int
  TextField* = object
    bounds: Bounds
    value, composition: string
    cursor, anchor, limit: int
    cursorX, anchorX, scroll: float
    lastPointerX, lastPointerScroll: float
    dragging: bool

  TextArea* = object
    bounds: Bounds
    rows, line, first: int
    lines: seq[TextField]

const
  textRowHeight = 30
  textAreaLimit = 128
  plum: Color = (91, 56, 90)
  ink: Color = (48, 34, 46)
  white: Color = (255, 252, 248)
  padding = 12

proc area*(box: Bounds; color: Color) =
  mink.fillRect(mink.toFloat(box.x), mink.toFloat(box.y),
                    mink.toFloat(box.w), mink.toFloat(box.h),
                    color.r, color.g, color.b, 255)

proc label*(text: string; x, y, scale: int; color: Color) =
  mink.drawText(text, mink.toFloat(x), mink.toFloat(y), scale,
                    color.r, color.g, color.b, 255)

proc contains*(box: Bounds; x, y: float): bool =
  x >= mink.toFloat(box.x) and x < mink.toFloat(box.x + box.w) and
  y >= mink.toFloat(box.y) and y < mink.toFloat(box.y + box.h)

proc clicked*(box: Bounds): bool =
  mink.mousePressed("left") and box.contains(mink.mouseX(), mink.mouseY())

proc verticalStack*(box: Bounds; gap: int): VerticalStack =
  doAssert box.w > 0 and box.h > 0 and gap >= 0
  VerticalStack(bounds: box, cursor: box.y, gap: gap)

proc takeRow*(stack: var VerticalStack; height: int): Bounds =
  let box = stack.bounds
  doAssert height > 0 and height <= box.y + box.h - stack.cursor
  result = (box.x, stack.cursor, box.w, height)
  stack.cursor += height + stack.gap

proc initButton*(box: Bounds; caption: string): Button =
  let width = mink.textCursorX(caption, system.len(caption), 1)
  Button(bounds: box, caption: caption,
         labelX: box.x + max(8, (box.w - mink.toInt(width)) div 2),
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

proc initMenuList*(box: Bounds; captions: openArray[string]; rowHeight, gap: int): MenuList =
  doAssert captions.len > 0 and captions.len <= 16, "A menu needs one to sixteen items"
  doAssert rowHeight >= 20 and gap >= 0, "Invalid menu spacing"
  var stack = verticalStack(box, gap)
  for caption in captions:
    result.items.add(initButton(stack.takeRow(rowHeight), caption))

proc menuSelection*(menu: MenuList): int =
  if menu.items.len == 0: -1 else: menu.focus

proc setMenuCaption*(menu: var MenuList; index: int; caption: string) =
  doAssert index >= 0 and index < menu.items.len, "Menu item is out of range"
  if menu.items[index].caption != caption:
    menu.items[index] = initButton(menu.items[index].bounds, caption)

proc moveMenu*(menu: var MenuList; backwards = false) =
  menu.focus = nextFocus(menu.focus, menu.items.len, backwards)

proc clickMenu*(menu: var MenuList): int =
  for index, item in menu.items:
    if item.clicked():
      menu.focus = index
      return index
  -1

proc drawMenu*(menu: MenuList) =
  for index, item in menu.items:
    let selected = index == menu.focus
    item.drawButton(focused = selected, primary = selected)

proc validLine(text: string; limit: int): bool =
  if system.len(text) > limit or validateUtf8(text) != -1:
    return false
  for ch in text:
    if ch < ' ' or ch == '\x7f':
      return false
  true

proc refresh(field: var TextField) =
  let usableWidth = mink.toFloat(field.bounds.w - padding * 2 - 2)
  field.cursorX = mink.textCursorX(field.value, field.cursor, 1)
  field.anchorX = if field.anchor == field.cursor: field.cursorX
                  else: mink.textCursorX(field.value, field.anchor, 1)
  field.scroll = max(0.0, min(field.scroll, field.cursorX))
  field.scroll = max(field.scroll, field.cursorX - usableWidth)

proc initTextField*(box: Bounds; value = ""; limit = 96): TextField =
  doAssert box.w >= 32 and box.h >= 24 and box.x >= 0 and box.y >= 0
  doAssert box.w <= mink.width() - box.x and box.h <= mink.height() - box.y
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
  let caret = mink.toInt(field.cursorX - field.scroll) + padding
  mink.setTextInputArea(box.x, box.y, box.w, box.h, min(box.w, max(0, caret)))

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

proc selectedText*(field: TextField): string =
  let first = min(field.cursor, field.anchor)
  let last = max(field.cursor, field.anchor)
  field.value[first..<last]

proc clipboardKey*(field: var TextField; key: string): bool =
  ## Call for Ctrl+C, Ctrl+X or Ctrl+V during a keyboard callback.
  ## Returns true only when the field changed.
  if field.composing(): return false
  case key
  of "c", "x":
    let selected = field.selectedText()
    if system.len(selected) > 0 and mink.setClipboardText(selected) and key == "x":
      return field.replace(min(field.cursor, field.anchor), max(field.cursor, field.anchor), "")
  of "v":
    return field.insert(mink.clipboardText())
  else: discard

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
  let localX = x - mink.toFloat(field.bounds.x + padding) + field.scroll
  field.cursor = mink.textIndexAt(field.value, localX, 1)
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
  let localX = x - mink.toFloat(field.bounds.x + padding) + field.scroll
  let index = mink.textIndexAt(field.value, localX, 1)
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
  let offset = mink.toFloat(left) - field.scroll
  area(box, if focused: plum else: (226, 214, 217))
  area((box.x + 2, box.y + 2, box.w - 4, box.h - 4),
       if focused: (249, 239, 244) else: white)
  mink.setDrawClip(left, box.y + 4, box.w - padding * 2, box.h - 8)
  if focused and field.cursor != field.anchor:
    mink.fillRect(offset + min(field.cursorX, field.anchorX), mink.toFloat(y - 2),
                      abs(field.cursorX - field.anchorX), 18, 218, 188, 215, 255)
  mink.drawText(field.value, offset, mink.toFloat(y), 1, ink.r, ink.g, ink.b, 255)
  if focused:
    mink.fillRect(offset + field.cursorX, mink.toFloat(y - 2), 1, 18,
                      plum.r, plum.g, plum.b, 255)
  mink.resetDrawClip()

proc drawComposition*(field: TextField; x, y: int) =
  if field.composing():
    label("Composing: " & field.composition, x, y, 1, plum)

proc rowBounds(editor: TextArea; row: int): Bounds =
  (editor.bounds.x, editor.bounds.y + row * textRowHeight, editor.bounds.w, textRowHeight)

proc splitTextLines*(value: string; limit = textAreaLimit + 1): seq[string] =
  doAssert limit > 0
  result = @[""]
  var index = 0
  while index < system.len(value):
    if result.len == limit:
      result[^1].add(value[index..<system.len(value)])
      break
    let ch = value[index]
    if ch == '\n' or ch == '\r':
      result.add("")
      if ch == '\r' and index + 1 < system.len(value) and value[index + 1] == '\n':
        inc index
    else:
      result[^1].add(ch)
    inc index

proc initTextArea*(box: Bounds; value = ""): TextArea =
  doAssert box.h >= textRowHeight and box.y >= 0 and box.h <= mink.height() - box.y
  result.bounds = box
  result.rows = box.h div textRowHeight
  let lines = splitTextLines(value)
  for i in 0..<min(textAreaLimit, lines.len):
    result.lines.add(initTextField(result.rowBounds(0), lines[i], limit = 128))
  discard result.lines[0].editKey("home")

proc text*(editor: TextArea): string =
  for i, line in editor.lines:
    if i > 0: result.add('\n')
    result.add(line.text())

proc composing*(editor: TextArea): bool = editor.lines[editor.line].composing()

proc preview*(editor: var TextArea; value: string) =
  editor.lines[editor.line].preview(value)

proc endInteraction*(editor: var TextArea) =
  editor.lines[editor.line].endInteraction()

proc syncInputArea*(editor: var TextArea) =
  editor.first = min(editor.first, min(editor.line, max(0, editor.lines.len - editor.rows)))
  editor.first = max(editor.first, editor.line - editor.rows + 1)
  editor.lines[editor.line].bounds = editor.rowBounds(editor.line - editor.first)
  editor.lines[editor.line].syncInputArea()

proc insert*(editor: var TextArea; value: string): bool =
  if '\n' notin value and '\r' notin value:
    return editor.lines[editor.line].insert(value)
  let pieces = splitTextLines(value)
  if pieces.len - 1 > textAreaLimit - editor.lines.len: return false
  let current = editor.lines[editor.line]
  let first = min(current.cursor, current.anchor)
  let last = max(current.cursor, current.anchor)
  var rows = pieces
  rows[0] = current.value[0..<first] & rows[0]
  rows[^1].add(current.value[last..<system.len(current.value)])
  for row in rows:
    if not validLine(row, 128): return false
  editor.lines[editor.line] = initTextField(editor.rowBounds(0), rows[0], limit = 128)
  for i in 1..<rows.len:
    inc editor.line
    editor.lines.insert(initTextField(editor.rowBounds(0), rows[i], limit = 128), editor.line)
  editor.lines[editor.line].cursor = system.len(pieces[^1])
  editor.lines[editor.line].anchor = editor.lines[editor.line].cursor
  editor.lines[editor.line].refresh()
  true

proc joinLines(editor: var TextArea; left: int): bool =
  let cursor = system.len(editor.lines[left].value)
  let merged = editor.lines[left].value & editor.lines[left + 1].value
  if not validLine(merged, 128): return false
  editor.lines[left] = initTextField(editor.rowBounds(0), merged, limit = 128)
  editor.lines.delete(left + 1)
  editor.line = left
  editor.lines[left].cursor = cursor
  editor.lines[left].anchor = cursor
  editor.lines[left].refresh()
  true

proc editKey*(editor: var TextArea; key: string; shift = false; control = false): bool =
  if editor.composing(): return false
  let line = editor.line
  let current = editor.lines[line]
  case key
  of "enter":
    return editor.insert("\n")
  of "up", "down":
    let target = line + (if key == "up": -1 else: 1)
    if target in 0..<editor.lines.len:
      let x = current.cursorX
      editor.endInteraction()
      editor.line = target
      let cursor = mink.textIndexAt(editor.lines[target].value, x, 1)
      editor.lines[target].cursor = cursor
      editor.lines[target].anchor = cursor
      editor.lines[target].refresh()
  of "backspace":
    if line > 0 and current.cursor == 0 and current.anchor == 0:
      return editor.joinLines(line - 1)
    return editor.lines[line].editKey(key, shift, control)
  of "delete":
    if line + 1 < editor.lines.len and current.cursor == system.len(current.value) and
        current.anchor == current.cursor:
      return editor.joinLines(line)
    return editor.lines[line].editKey(key, shift, control)
  of "v":
    if control: return editor.insert(mink.clipboardText())
  of "c", "x":
    if control: return editor.lines[line].clipboardKey(key)
  else:
    return editor.lines[line].editKey(key, shift, control)

proc startPointer*(editor: var TextArea; x, y: float) =
  if editor.composing() or not editor.bounds.contains(x, y): return
  editor.endInteraction()
  let row = mink.toInt(y - mink.toFloat(editor.bounds.y)) div textRowHeight
  editor.line = min(editor.lines.high, editor.first + row)
  editor.lines[editor.line].bounds = editor.rowBounds(editor.line - editor.first)
  editor.lines[editor.line].startPointer(x)

proc movePointer*(editor: var TextArea; x: float): bool =
  editor.lines[editor.line].movePointer(x)

proc stopPointer*(editor: var TextArea) =
  editor.lines[editor.line].stopPointer()

proc drawArea*(editor: TextArea; focused: bool) =
  area(editor.bounds, white)
  for index in editor.first..<min(editor.lines.len, editor.first + editor.rows):
    var field = editor.lines[index]
    field.bounds = editor.rowBounds(index - editor.first)
    field.drawField(focused and index == editor.line)

proc drawComposition*(editor: TextArea; x, y: int) =
  editor.lines[editor.line].drawComposition(x, y)
