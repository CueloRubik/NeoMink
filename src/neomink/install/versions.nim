import std/[algorithm, json, os, posix, sets, strutils, tempfiles]

type
  InstallationError* = object of CatchableError
  Version = object
    name: string
    core: array[3, int]
    qualifier: seq[string]
  InstalledRuntime* = object
    launcher*: string
    nativeCli*, nativeDesktop*, workspace*: bool
  Installation = object
    version: Version
    launcher, diagnostic: string
  Inventory = object
    active: string
    entries: seq[Installation]

const
  receiptName* = ".neomink-install-v1"
  nativeReceiptName* = ".neomink-native-cli-v1"
  desktopReceiptName* = ".neomink-native-desktop-v1"
  launcherFiles* = ["NeoMink", "NeoMink-Desktop", "neomink_package.py", "neomink_worker.py"]
  iconNames* = ["neomink-app-008", "neomink-project-014"]
  iconSizes* = [32, 48, 64, 128, 256]
  regularFiles = ["NeoMink", "neomink_package.py", "neomink_worker.py",
                  "motor/neomink", "motor/runtime/nim/system.nim",
                  "motor/runtime/guest/mink.nim", "motor/lib/libSDL3.so.0", "Linux/neomink.xml"]

proc renameNative(source, destination: cstring): cint {.importc: "rename", header: "<stdio.h>".}

proc refuse*(message: string) {.noreturn.} =
  raise newException(InstallationError, message)

proc versionOf(name: string): Version =
  if name.len notin 1..80: return
  let parts = name.split('-', maxsplit = 1)
  let core = parts[0].split('.')
  if core.len != 3: return
  for i, number in core:
    if number.len notin 1..9 or number.find(AllChars - Digits) >= 0: return
    result.core[i] = parseInt(number)
  if parts.len == 2:
    let qualifier = parts[1].split({'.', '-'})
    for token in qualifier:
      if token.len == 0 or token.find(AllChars - (Letters + Digits)) >= 0: return
    result.qualifier = qualifier
  result.name = name

proc compareVersions(a, b: Version): int =
  for i in 0..2:
    result = cmp(a.core[i], b.core[i])
    if result != 0: return
  result = cmp(a.qualifier.len == 0, b.qualifier.len == 0)
  if result != 0: return
  for i in 0..<min(a.qualifier.len, b.qualifier.len):
    let left = a.qualifier[i]
    let right = b.qualifier[i]
    let leftNumeric = left.find(AllChars - Digits) == -1
    let rightNumeric = right.find(AllChars - Digits) == -1
    if leftNumeric and rightNumeric:
      let x = left.strip(trailing = false, chars = {'0'})
      let y = right.strip(trailing = false, chars = {'0'})
      result = cmp(x.len, y.len)
      if result == 0: result = cmp(x, y)
    elif leftNumeric != rightNumeric:
      result = cmp(rightNumeric, leftNumeric)
    else:
      result = cmp(left, right)
    if result != 0: return
  result = cmp(a.qualifier.len, b.qualifier.len)

proc mode*(path: string): Mode =
  var data: Stat
  if lstat(path.cstring, data) == 0: return data.st_mode
  let error = osLastError()
  if error notin [OSErrorCode(ENOENT), OSErrorCode(ENOTDIR)]: raiseOSError(error, path)

proc executable*(path: string): bool =
  S_ISREG(mode(path)) and access(path.cstring, X_OK) == 0

proc requireBundleFile(path: string) =
  if not S_ISREG(mode(path)): refuse("Incomplete NeoMink bundle: " & path)

proc validateBundle(folder: string; nativeCli = false) =
  for directory in ["motor", "Linux"]:
    if not S_ISDIR(mode(folder / directory)):
      refuse("Incomplete NeoMink bundle: " & (folder / directory))
  for name in regularFiles: requireBundleFile(folder / name)
  let helper = folder / "neomink_export.py"
  let desktop = folder / "NeoMink-Desktop"
  let hasLegacyHelper = not nativeCli and mode(helper) != 0
  requireBundleFile(if hasLegacyHelper: helper else: desktop)
  for icon in iconNames:
    for size in iconSizes:
      requireBundleFile(folder / "Linux" / (icon & "-" & $size & ".png"))
  for path in [folder / "NeoMink", folder / "motor/neomink", desktop]:
    if path == desktop and hasLegacyHelper: continue
    if not executable(path): refuse("NeoMink executable lacks execute permission: " & path)

proc validateInstallVersion*(version: string) =
  if versionOf(version).name.len == 0: refuse("The bundle reported an invalid version.")

proc validateInstallSource*(folder: string) =
  if not S_ISDIR(mode(folder)): refuse("Incomplete NeoMink bundle: " & folder)
  validateBundle(folder, nativeCli = true)

proc matchesReceipt(path, version: string): bool =
  if not S_ISREG(mode(path)): return false
  let input = open(path, fmRead)
  defer: input.close()
  var bytes: array[128, char]
  let count = input.readBuffer(addr bytes[0], bytes.len)
  count == version.len + 1 and bytes[0..<count].join("") == version & "\n"

proc lookupRuntime(root, name: string): InstalledRuntime =
  let version = versionOf(name)
  if version.name.len == 0: refuse("Invalid NeoMink version.")
  let folder = root / name
  let launcher = folder / "NeoMink"
  let motor = folder / "motor"
  if not S_ISDIR(mode(folder)) or not executable(launcher) or
      not S_ISDIR(mode(motor)) or not executable(motor / "neomink"):
    refuse("NeoMink " & name & " is missing or incomplete.")
  let receipt = folder / receiptName
  if mode(receipt) != 0:
    if not matchesReceipt(receipt, name): refuse("Invalid NeoMink installation receipt: " & receipt)
    validateBundle(folder)
  let nativeReceipt = folder / nativeReceiptName
  if mode(nativeReceipt) != 0:
    if not matchesReceipt(nativeReceipt, name) or not executable(folder / "NeoMink-Desktop"):
      refuse("Invalid NeoMink native launcher receipt: " & nativeReceipt)
    result.nativeCli = true
  let desktopReceipt = folder / desktopReceiptName
  if mode(desktopReceipt) != 0:
    if not result.nativeCli or not matchesReceipt(desktopReceipt, name):
      refuse("Invalid NeoMink desktop launcher receipt: " & desktopReceipt)
    result.nativeDesktop = true
    result.workspace = version.core[0] > 1 or (version.core[0] == 1 and version.core[1] >= 1)
  result.launcher = launcher

proc managedVersion*(link, root: string; allowDispatcher = false): string =
  let linkMode = mode(link)
  if linkMode == 0: return
  if not S_ISLNK(linkMode):
    refuse("A different executable already exists at " & link)
  let target = absolutePath(expandSymlink(link), link.parentDir).normalizedPath()
  if allowDispatcher and target.extractFilename == "dispatch" and
      dirExists(target.parentDir) and expandFilename(target.parentDir) == root:
    return
  let folder = target.parentDir
  if target.extractFilename != "NeoMink" or versionOf(folder.extractFilename).name.len == 0 or
      (folder.parentDir != root and
       (not dirExists(folder.parentDir) or expandFilename(folder.parentDir) != root)):
    refuse("Not a managed NeoMink link: " & link)
  folder.extractFilename

proc activeRuntime*(root: string): InstalledRuntime =
  let name = managedVersion(root / "current", root)
  if name.len == 0:
    refuse("No active runtime. Run mink versions, then mink use <version>.")
  lookupRuntime(root, name)

proc inventory(root: string): Inventory =
  result.active = managedVersion(root / "current", root)
  var names = initHashSet[string]()
  for _, name in walkDir(root, relative = true): names.incl(name)
  if result.active.len != 0: names.incl(result.active)
  for name in names:
    let version = versionOf(name)
    if version.name.len == 0: continue
    var item = Installation(version: version)
    try:
      item.launcher = lookupRuntime(root, name).launcher
    except CatchableError as err:
      item.diagnostic = err.msg
    result.entries.add(item)
  result.entries.sort(proc (a, b: Installation): int =
    result = compareVersions(b.version, a.version)
    if result == 0: result = cmp(b.version.name, a.version.name))

proc showVersions*(root: string; machine: bool) =
  let installed = inventory(root)
  var versions = newJArray()
  var unavailable = newJArray()
  for item in installed.entries:
    let name = item.version.name
    let active = name == installed.active
    if item.diagnostic.len == 0:
      versions.add(%*{"version": name, "active": active, "launcher": item.launcher})
    else:
      unavailable.add(%*{"version": name, "active": active, "diagnostic": item.diagnostic})
  if machine:
    let active = if installed.active.len > 0: %installed.active else: newJNull()
    echo (%*{"active": active, "versions": versions, "unavailable": unavailable}).pretty()
  else:
    for item in versions:
      echo item["version"].getStr(), (if item["active"].getBool(): " (active)" else: "")
    for item in unavailable:
      let mark = if item["active"].getBool(): " (active, unavailable)" else: " (unavailable)"
      echo item["version"].getStr(), mark, ": ", item["diagnostic"].getStr()

proc recoveryVersion(root: string; older: bool): string =
  let installed = inventory(root)
  let active = versionOf(installed.active)
  if older and active.name.len == 0:
    refuse("No active runtime. Run mink use --latest.")
  for item in installed.entries:
    if item.diagnostic.len == 0 and (not older or compareVersions(item.version, active) < 0):
      return item.version.name
  refuse(if older: "No older NeoMink installation is available."
         else: "No complete NeoMink installation is available.")

proc replacePath*(source, target: string) =
  if renameNative(source.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)

proc replaceLink*(path, target: string) =
  createDir(path.parentDir)
  let staged = createTempDir(".neomink-link-", "", path.parentDir)
  defer: removeDir(staged)
  let link = staged / "link"
  createSymlink(target, link)
  replacePath(link, path)

proc activateRuntime*(root, requested: string; older = false): string =
  result = if older or requested == "--latest": recoveryVersion(root, older) else: requested
  let target = lookupRuntime(root, result).launcher
  let current = root / "current"
  discard managedVersion(current, root)
  replaceLink(current, target)
