import std/[os, tempfiles]
import neomink/desktop/editor/source_files
import neomink/desktop/tree

proc test() =
  let root = createTempDir("neomink-tree-", "")
  defer: removeDir(root)
  newFolder(root, "assets")
  newFolder(root, "assets/nested")
  writeFile(root / "assets" / "nested" / "tex.txt", "asset")
  writeFile(root / ".hidden", "outside the visible tree")
  writeFile(root / "assets" / ".hidden", "not included in an item copy")
  createSymlink(root / "assets", root / "link")
  var catalog: ProjectTree
  catalog.refresh(root)
  doAssert catalog.items.len == 1 and catalog.items[0].path == "assets"
  discard catalog.select(root, 0)
  doAssert catalog.items[1].path == "assets/nested"

  duplicateEntry(root, "assets", "backup")
  doAssert readFile(root / "backup/nested/tex.txt") == "asset"
  doAssert not fileExists(root / "backup" / ".hidden")
  renameEntry(root, "backup/nested/tex.txt", "backup/texture.txt")
  doAssert not fileExists(root / "backup/nested/tex.txt")
  doAssert readFile(root / "backup/texture.txt") == "asset"

  try:
    duplicateEntry(root, "assets", "backup")
    doAssert false
  except OSError: discard
  try:
    deleteEntry(root, "backup")
    doAssert false
  except IOError: discard
  try:
    renameEntry(root, "link/nested", "invalid")
    doAssert false
  except OSError: discard

  deleteEntry(root, "backup/nested")
  deleteEntry(root, "backup/texture.txt")
  deleteEntry(root, "backup")
  doAssert not dirExists(root / "backup")

test()
