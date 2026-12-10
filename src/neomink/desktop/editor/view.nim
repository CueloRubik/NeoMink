import std/[algorithm, strutils, unicode]
import ../../platform/display
import ../palette
import ./[document, lexer]

type
  EditorView* = object
    top*, left*: int
  EditorArea* = tuple[x, y, width, height: int]
  VisualLine = object
    sourceOffsets, displayOffsets: seq[int]
    text: string

const
  rowHeight* = 20
  gutter = 66
  segmentLimit = 140

proc segment(doc: Document; line, left: int): VisualLine =
  let start = doc.lineStart(line)
  let stop = doc.lineEnd(line)
  var offset = start
  for _ in 0..<left:
    if offset == stop: break
    offset = doc.nextPosition(offset)
  result.sourceOffsets.add(offset)
  result.displayOffsets.add(0)
  var columns = left
  for _ in 0..<segmentLimit:
    if offset == stop: break
    let next = doc.nextPosition(offset)
    let rune = doc.text().runeAt(offset)
    case rune.int
    of 9:
      let spaces = 4 - columns mod 4
      result.text.add(repeat(' ', spaces))
      columns += spaces
    of 0..8, 10..31, 127..159: inc columns
    else:
      result.text.add(doc.text()[offset..<next])
      inc columns
    offset = next
    result.sourceOffsets.add(offset)
    result.displayOffsets.add(result.text.len)

proc xAt(line: VisualLine; offset: int): float =
  if line.text.len == 0: return 0
  let column = clamp(line.sourceOffsets.lowerBound(offset), 0, line.sourceOffsets.high)
  codeCursorX(line.text, line.displayOffsets[column])

proc positionAt*(view: EditorView; doc: Document; area: EditorArea; x, y: float): int =
  let line = clamp(view.top + max(0, (int(y) - area.y) div rowHeight), 0, doc.lineCount() - 1)
  let shown = doc.segment(line, view.left)
  let goal = x - (area.x + gutter).float
  result = shown.sourceOffsets[0]
  if goal <= 0 or shown.text.len == 0: return
  var closest = goal
  for i in 1..<shown.sourceOffsets.len:
    let distance = abs(codeCursorX(shown.text, shown.displayOffsets[i]) - goal)
    if distance < closest:
      closest = distance
      result = shown.sourceOffsets[i]

proc originColumn(doc: Document; line, position: int): int =
  runeLen(doc.text()[doc.lineStart(line)..<min(doc.lineEnd(line), position)])

proc ensureCaret*(view: var EditorView; doc: Document; area: EditorArea) =
  let position = doc.selection().caret
  let line = doc.positionLine(position)
  let rows = max(1, area.height div rowHeight)
  view.top = min(view.top, max(0, doc.lineCount() - rows))
  if line < view.top:
    view.top = line
  elif line >= view.top + rows:
    view.top = line - rows + 1
  let column = doc.originColumn(line, position)
  if column < view.left:
    view.left = column
  if column - view.left >= segmentLimit:
    view.left = max(0, column - 55)
  var shown = doc.segment(line, view.left)
  let budget = (area.width - gutter - 12).float
  while column > view.left and (position > shown.sourceOffsets[^1] or shown.xAt(position) > budget):
    view.left = min(column, view.left + 8)
    shown = doc.segment(line, view.left)

proc reposition*(doc: var Document; key: string; extended: bool; rows: int) =
  let caret = doc.selection().caret
  let line = doc.positionLine(caret)
  let (first, last) = doc.selectionBounds()
  var target = caret
  case key
  of "left": target = if not extended and first != last: first else: doc.previousPosition(caret)
  of "right": target = if not extended and first != last: last else: doc.nextPosition(caret)
  of "home": target = doc.lineStart(line)
  of "end": target = doc.lineEnd(line)
  of "up", "down", "pageup", "pagedown":
    let distance = case key
      of "up": -1
      of "down": 1
      of "pageup": -rows
      else: rows
    let newLine = clamp(line + distance, 0, doc.lineCount() - 1)
    target = doc.lineStart(newLine)
    let stop = doc.lineEnd(newLine)
    for _ in 0..<doc.originColumn(line, caret):
      if target >= stop: break
      target = doc.nextPosition(target)
  else: discard
  doc.moveCaret(target, extended)

proc render*(display: ptr Display; view: EditorView; doc: Document; area: EditorArea;
             active: bool; composition: string; nimSyntax = true) =
  display.setClip(area.x, area.y, area.width, area.height)
  let (first, last) = doc.selectionBounds()
  let caret = doc.selection().caret
  let current = doc.positionLine(caret)
  let textX = area.x + gutter
  display.fill([area.x.cfloat, area.y.cfloat, (gutter - 10).cfloat, area.height.cfloat], editor)
  display.fill([(textX - 10).cfloat, area.y.cfloat, 1.cfloat, area.height.cfloat], border)
  for row in 0..<min(area.height div rowHeight, doc.lineCount() - view.top):
    let line = view.top + row
    let y = area.y + row * rowHeight
    let shown = doc.segment(line, view.left)
    let lineNumber = $(line + 1)
    let digits = int(codeCursorX(lineNumber, lineNumber.len))
    let lineColor = if line == current: background else: editor
    if line == current:
      if active: display.fill([area.x.cfloat, y.cfloat, 2.cfloat, rowHeight.cfloat], accent)
      display.fill([(textX - 9).cfloat, y.cfloat, (area.width - gutter + 9).cfloat,
                    rowHeight.cfloat], lineColor)
    display.drawCode(lineNumber, textX - 20 - digits, y,
                     if line == current: ink else: secondary)
    if view.left == 0:
      for index, ch in shown.text:
        if ch != ' ': break
        if index > 0 and index mod 2 == 0:
          let indentX = textX + int(codeCursorX(shown.text, index))
          display.fill([indentX.cfloat, y.cfloat, 1.cfloat, rowHeight.cfloat], border)
    if first < last and first <= shown.sourceOffsets[^1] and last > shown.sourceOffsets[0]:
      let beginX = shown.xAt(first)
      let endX = shown.xAt(last)
      display.roundedRect(textX + int(min(beginX, endX)), y + 1,
                          int(max(4.0, abs(endX - beginX))), rowHeight - 2, 8,
                          palette.selection)
    display.drawCode(shown.text, textX, y, ink)
    if nimSyntax and highlightCode:
      for token in shown.text.lexemes():
        if token.kind == plain: continue
        let color = case token.kind
          of keyword: (if lightEnabled: [48.cint, 76, 140, 255] else: [113.cint, 196, 255, 255])
          of literal: (if lightEnabled: [43.cint, 99, 60, 255] else: [166.cint, 234, 137, 255])
          of comment: secondary
          of number: (if lightEnabled: [119.cint, 78, 0, 255] else: [255.cint, 182, 97, 255])
          of plain: ink
        let x = textX + int(codeCursorX(shown.text, token.first))
        let endX = textX + int(codeCursorX(shown.text, token.last))
        let insideSelection = first < last and x < textX + int(shown.xAt(last)) and
                              endX > textX + int(shown.xAt(first))
        if not insideSelection and endX > x:
          display.fill([x.cfloat, y.cfloat, (endX - x).cfloat, rowHeight.cfloat], lineColor)
          display.drawCode(shown.text[token.first..<token.last], x, y, color)
    if active and line == current and caret >= shown.sourceOffsets[0] and caret <= shown.sourceOffsets[^1]:
      let x = textX + int(shown.xAt(caret))
      display.fill([x.cfloat, y.cfloat, 1.cfloat, 17.cfloat], accent)
      if composition.len > 0:
        display.drawCode(composition, x + 2, y, accent)
      display.setTextInputArea(clamp(x, area.x, area.x + area.width - 20).cint,
                               y.cint, 20, 18, 0)
  let visibleRows = area.height div rowHeight
  if doc.lineCount() > visibleRows:
    let thumb = max(22, area.height * visibleRows div doc.lineCount())
    let offset = view.top * (area.height - thumb) div (doc.lineCount() - visibleRows)
    display.fill([(area.x + area.width - 5).cfloat, (area.y + offset).cfloat,
                  3.cfloat, thumb.cfloat], border)
  display.resetClip()


proc renderOverview*(display: ptr Display; view: EditorView; doc: Document; area: EditorArea) =
  let total = doc.lineCount()
  let rows = max(1, area.height div rowHeight)
  display.fill([area.x.cfloat, area.y.cfloat, area.width.cfloat, area.height.cfloat], panel)
  display.fill([area.x.cfloat, area.y.cfloat, 1.cfloat, area.height.cfloat], border)
  let mapRows = min(total, max(1, area.height div 3))
  let span = max(1, area.height - 8)
  for row in 0..<mapRows:
    let line = row * total div mapRows
    let length = min(56, doc.lineEnd(line) - doc.lineStart(line))
    if length == 0: continue
    let y = area.y + 4 + row * span div mapRows
    let tint = if line >= view.top and line < view.top + rows: secondary else: border
    display.fill([(area.x + 7).cfloat, y.cfloat, length.cfloat, 2.cfloat], tint)
  if total > rows:
    let thumb = max(14, span * rows div total)
    let y = area.y + 4 + (span - thumb) * view.top div max(1, total - rows)
    display.roundedRect(area.x + area.width - 6, y, 3, thumb, 1, accent)
