import std/[os, sets, tempfiles]
import neomink/desktop/examples

proc checkCatalog() =
  let folder = createTempDir("neomink-catalog-", "")
  defer: removeDir(folder)
  var labels = initHashSet[string]()
  for category in ExampleCategory:
    for index, example in category.examplesIn():
      doAssert example.label notin labels
      labels.incl(example.label)
      let target = folder / example.label
      doAssert createExampleCopy(index, target, category) == target
      doAssert readFile(target / "main.nim") == example.source
      doAssert readFile(target / "README.md") == example.guide
      if example.manifest.len > 0:
        doAssert readFile(target / "neomink.json") == example.manifest
      for asset in example.assets:
        doAssert readFile(target / "assets" / asset.name) == asset.content
  doAssert labels.len == 45

checkCatalog()
