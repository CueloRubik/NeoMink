import std/[algorithm, monotimes, strutils, times]
import neomink/desktop/editor/document

proc elapsedMs(started: MonoTime): float =
  float((getMonoTime() - started).inNanoseconds) / 1_000_000

var source = newStringOfCap(500_000)
for line in 0..<10_000:
  source.add("let variable_" & $line & " = \"café\"\n")

let started = getMonoTime()
var doc = initDocument(source)
let opening = elapsedMs(started)
doAssert doc.lineCount() == 10_001
var samples: seq[float]

for count in 0..<120:
  let line = (count * 83) mod 10_000
  doc.moveCaret(doc.lineEnd(line))
  let startEdit = getMonoTime()
  doAssert doc.insert(" # comentario")
  samples.add(elapsedMs(startEdit))
  doAssert doc.lineText(line).endsWith(" # comentario")
  doc.undo()
doAssert doc.text() == source
samples.sort()
let median = samples[samples.len div 2]
let p95 = samples[samples.len * 95 div 100]
echo "10,000-line document opened in ", formatFloat(opening, ffDecimal, 2),
     " ms; edit median ", formatFloat(median, ffDecimal, 2),
     " ms; p95 ", formatFloat(p95, ffDecimal, 2), " ms"
