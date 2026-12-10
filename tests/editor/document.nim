import neomink/desktop/editor/document

block:
  var doc = initDocument("# café\r\n\tlet niño = 1\r\n")
  doAssert doc.lineCount() == 3
  doAssert doc.lineText(0) == "# café"
  let accent = doc.lineEnd(0)
  doc.moveCaret(accent)
  doc.erase(true)
  doAssert doc.lineText(0) == "# caf"
  doAssert doc.dirty()
  doc.undo()
  doAssert doc.lineText(0) == "# café" and not doc.dirty()
  doc.redo()
  doAssert doc.lineText(0) == "# caf"
  doc.markSaved()
  doAssert not doc.dirty()
  doc.moveCaret(doc.lineStart(1))
  doAssert doc.insert("ñ\n🟢")
  doAssert doc.text() == "# caf\r\nñ\r\n🟢\tlet niño = 1\r\n"
  doAssert doc.findNext("niño")
  doAssert doc.selectedText() == "niño"
  doAssert doc.findNext("café") == false
  doAssert doc.selectedText() == "niño"
  doc.undo()
  doAssert doc.text() == "# caf\r\n\tlet niño = 1\r\n"
  doAssert not doc.insert("\xff")
  doAssert not doc.dirty()

block:
  var doc = initDocument("one\r\ntwo\nthree\rfour")
  doc.moveCaret(doc.lineStart(1))
  doc.erase(true)
  doAssert doc.text() == "onetwo\nthree\rfour"
  doc.undo()
  doAssert doc.text() == "one\r\ntwo\nthree\rfour"
  doAssert doc.selection().caret == doc.lineStart(1)

block:
  var doc = initDocument("")
  doAssert doc.lineCount() == 1
  doc.erase(true)
  doAssert doc.text() == ""
  doAssert doc.insert("💠")
  doAssert doc.selection() == (4, 4)
  doc.moveCaret(doc.previousPosition(4))
  doAssert doc.selection() == (0, 0)
  doc.undo()
  doAssert doc.text() == ""
  doc.redo()
  doAssert doc.text() == "💠"
