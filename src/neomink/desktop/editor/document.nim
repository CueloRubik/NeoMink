import std/[algorithm, strutils, unicode]

const
  documentLimit* = 1024 * 1024
  historyLimit = 256

type
  Selection* = tuple[anchor, caret: int]
  Edit = object
    start: int
    removed, inserted: string
    before, after: Selection
  Document* = object
    source, saved, newline: string
    starts: seq[int]
    cursor: Selection
    undoStack, redoStack: seq[Edit]

proc indexLines(doc: var Document) =
  doc.starts = @[0]
  var i = 0
  while i < doc.source.len:
    case doc.source[i]
    of '\r', '\n':
      if doc.source[i] == '\r' and i + 1 < doc.source.len and doc.source[i + 1] == '\n':
        inc i
      doc.starts.add(i + 1)
    else: discard
    inc i

proc validText(text: string): bool =
  text.len <= documentLimit and '\0' notin text and validateUtf8(text) == -1

proc initDocument*(source: string): Document =
  if not validText(source):
    raise newException(ValueError, "Choose a UTF-8 text file up to 1 MiB.")
  result.source = source
  result.saved = source
  result.newline = "\n"
  let endOfLine = source.find({'\n', '\r'})
  if endOfLine >= 0 and source[endOfLine] == '\r':
    result.newline = if endOfLine + 1 < source.len and source[endOfLine + 1] == '\n': "\r\n" else: "\r"
  result.indexLines()

proc text*(doc: Document): lent string = doc.source
proc savedText*(doc: Document): lent string = doc.saved
proc dirty*(doc: Document): bool = doc.source != doc.saved
proc markSaved*(doc: var Document) = doc.saved = doc.source
proc selection*(doc: Document): Selection = doc.cursor
proc lineCount*(doc: Document): int = doc.starts.len
proc lineStart*(doc: Document; line: int): int = doc.starts[line]

proc lineEnd*(doc: Document; line: int): int =
  if line == doc.starts.high: return doc.source.len
  result = doc.starts[line + 1] - 1
  if doc.source[result] == '\n' and result > 0 and doc.source[result - 1] == '\r':
    dec result

proc lineText*(doc: Document; line: int): string =
  doc.source[doc.lineStart(line)..<doc.lineEnd(line)]

proc positionLine*(doc: Document; position: int): int =
  doc.starts.upperBound(position) - 1

proc isBoundary(doc: Document; position: int): bool =
  if position < 0 or position > doc.source.len: return false
  if position == 0 or position == doc.source.len: return true
  let current = doc.source[position]
  (current.ord and 0xc0) != 0x80 and
    (current != '\n' or doc.source[position - 1] != '\r')

proc previousPosition*(doc: Document; position: int): int =
  result = max(0, position - 1)
  while not doc.isBoundary(result): dec result

proc nextPosition*(doc: Document; position: int): int =
  result = min(doc.source.len, position + 1)
  while not doc.isBoundary(result): inc result

proc select*(doc: var Document; anchor, caret: int) =
  if doc.isBoundary(anchor) and doc.isBoundary(caret):
    doc.cursor = (anchor, caret)

proc moveCaret*(doc: var Document; position: int; extending = false) =
  doc.select(if extending: doc.cursor.anchor else: position, position)

proc selectionBounds*(doc: Document): tuple[first, last: int] =
  (min(doc.cursor.anchor, doc.cursor.caret), max(doc.cursor.anchor, doc.cursor.caret))

proc selectedText*(doc: Document): string =
  let (first, last) = doc.selectionBounds()
  doc.source[first..<last]

proc apply(doc: var Document; start, count: int; text: string; cursor: Selection) =
  doc.source = doc.source[0..<start] & text & doc.source[start + count..<doc.source.len]
  doc.cursor = cursor
  doc.indexLines()

proc normalizedEntry(doc: Document; newText: string): string =
  newText.replace("\r\n", "\n").replace("\r", "\n").replace("\n", doc.newline)

proc remember(stack: var seq[Edit]; change: sink Edit) =
  # Limit undo data as well as the number of operations for large pastes.
  var bytes = change.removed.len + change.inserted.len
  var first = stack.len
  while first > 0 and stack.len - first < historyLimit - 1:
    let older = stack[first - 1]
    bytes += older.removed.len + older.inserted.len
    if bytes > 4 * documentLimit: break
    dec first
  if first > 0: stack = stack[first..<stack.len]
  stack.add(change)

proc insert*(doc: var Document; newText: string): bool =
  if not validText(newText): return false
  let normalized = doc.normalizedEntry(newText)
  let (first, last) = doc.selectionBounds()
  if doc.source.len - (last - first) + normalized.len > documentLimit: return false
  let removed = doc.source[first..<last]
  if removed == normalized: return true
  let endPosition = first + normalized.len
  let change = Edit(start: first, removed: removed, inserted: normalized,
                    before: doc.cursor, after: (endPosition, endPosition))
  doc.apply(first, removed.len, normalized, change.after)
  # Insertion adjacent to a bare CR or LF can form a CRLF pair.
  if not doc.isBoundary(doc.cursor.caret):
    doc.moveCaret(doc.nextPosition(doc.cursor.caret))
  var recorded = change
  recorded.after = doc.cursor
  doc.undoStack.remember(recorded)
  doc.redoStack.setLen(0)
  true

proc erase*(doc: var Document; backward: bool) =
  let old = doc.cursor
  if old.anchor == old.caret:
    let other = if backward: doc.previousPosition(old.caret) else: doc.nextPosition(old.caret)
    if other == old.caret: return
    doc.select(old.caret, other)
  if doc.insert(""):
    doc.undoStack[^1].before = old

proc undo*(doc: var Document) =
  if doc.undoStack.len == 0: return
  let change = doc.undoStack.pop()
  doc.apply(change.start, change.inserted.len, change.removed, change.before)
  doc.redoStack.remember(change)

proc redo*(doc: var Document) =
  if doc.redoStack.len == 0: return
  let change = doc.redoStack.pop()
  doc.apply(change.start, change.removed.len, change.inserted, change.after)
  doc.undoStack.remember(change)

proc findNext*(doc: var Document; query: string): bool =
  if query.len == 0 or not validText(query): return false
  let needle = doc.normalizedEntry(query)
  let bound = doc.selectionBounds().last
  for range in [(bound, doc.source.len), (0, bound)]:
    var position = doc.source.find(needle, range[0])
    while position >= 0 and position < range[1]:
      if doc.isBoundary(position) and doc.isBoundary(position + needle.len):
        doc.select(position, position + needle.len)
        return true
      position = doc.source.find(needle, position + 1)
