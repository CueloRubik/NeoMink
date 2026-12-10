import std/[os, sequtils, tempfiles]
import neomink/desktop/editor/[document, source_files]

proc test() =
  let root = createTempDir("minkify-model-", "")
  defer: removeDir(root)
  let dir = root / "código"
  createDir(dir)
  let path = dir / "módulo.nim"
  writeFile(path, "ñ\r\n")
  setFilePermissions(path, {fpUserRead, fpUserWrite, fpGroupRead})
  var file = loadSource(root, "código/módulo.nim")
  file.document.moveCaret(file.document.lineEnd(0))
  doAssert file.document.insert(" 💠")
  file.writeSource(root)
  doAssert readFile(path) == "ñ 💠\r\n"
  doAssert getFilePermissions(path) == {fpUserRead, fpUserWrite, fpGroupRead}
  doAssert not file.document.dirty()
  writeFile(path, "changed externally\r\n")
  doAssert file.document.insert(" still unsaved")
  try:
    file.writeSource(root)
    doAssert false
  except ExternalChange: discard
  doAssert file.document.dirty()
  doAssert readFile(path) == "changed externally\r\n"
  doAssert toSeq(walkDir(dir)).len == 1
  createSymlink(dir, root / "link")
  for badPath in ["../módulo.nim", "link/módulo.nim", path]:
    try:
      discard loadSource(root, badPath)
      doAssert false
    except CatchableError: discard

test()
