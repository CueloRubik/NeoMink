import std/[os, osproc, posix, streams, strutils, tempfiles]
import ../platform/private_file
import ../project/publication
import ./versions

const
  dispatcherTrailer = "NeoMink managed launcher ELF v1\n"
  legacyDispatcherMarker = "# NeoMink managed launcher"
  mime = "application/x-neomink-app"
  appId = "neomink.desktop"

proc managedDispatcher(path: string; allowLegacy = false): bool =
  if not S_ISREG(mode(path)): return false
  let input = open(path)
  defer: input.close()
  var prefix = newString(128)
  prefix.setLen(input.readBuffer(addr prefix[0], prefix.len))
  if not prefix.startsWith("\x7fELF"):
    return allowLegacy and legacyDispatcherMarker in prefix
  let length = input.getFileSize()
  if length < dispatcherTrailer.len: return false
  input.setFilePos(length - dispatcherTrailer.len)
  var trailer = newString(dispatcherTrailer.len)
  input.readBuffer(addr trailer[0], trailer.len) == trailer.len and trailer == dispatcherTrailer

proc reportedVersion(source: string): string =
  let launcher = source / "NeoMink-Desktop"
  let process = startProcess(launcher, args = ["--version"], options = {poStdErrToStdOut})
  defer: process.close()
  if process.waitForExit(5000) != 0:
    refuse("Could not read the bundled NeoMink version.")
  let message = process.outputStream.readAll().splitWhitespace()
  if message.len < 2 or message[0] != "NeoMink":
    refuse("The bundle reported an invalid version.")
  validateInstallVersion(message[1])
  message[1]

proc copyPayloadFile(source, target: string) =
  let sourceMode = mode(source)
  if not S_ISREG(sourceMode): refuse("Expected a regular installation file: " & source)
  copyFile(source, target)
  let plain = {fpUserRead, fpUserWrite, fpGroupRead, fpOthersRead}
  setFilePermissions(target,
    if (sourceMode and Mode(S_IXUSR)) != 0: plain + {fpUserExec, fpGroupExec, fpOthersExec}
    else: plain)

proc copyTree(source, target: string) =
  createDir(target)
  for kind, path in walkDir(source, relative = true, checkDir = true):
    case kind
    of pcFile: copyPayloadFile(source / path, target / path)
    of pcDir: copyTree(source / path, target / path)
    else: refuse("Unsupported installation entry: " & (source / path))

proc putFile(source, target: string) =
  createDir(target.parentDir)
  let stage = createTempDir(".neomink-file-", "", target.parentDir)
  defer: removeDir(stage)
  let copy = stage / "file"
  copyPayloadFile(source, copy)
  replacePath(copy, target)

proc putText(content, target: string) =
  createDir(target.parentDir)
  let stage = createTempDir(".neomink-file-", "", target.parentDir)
  defer: removeDir(stage)
  let file = stage / "file"
  writeFile(file, content)
  setFilePermissions(file, {fpUserRead, fpUserWrite, fpGroupRead, fpOthersRead})
  replacePath(file, target)

proc writeReceipts(folder, version: string) =
  for receipt in [receiptName, nativeReceiptName, desktopReceiptName]:
    putText(version & "\n", folder / receipt)

proc installRuntime(source, destination, version: string) =
  if mode(destination) != 0:
    validateInstallSource(destination)
    writeReceipts(destination, version)
    return
  let stage = createTempDir(".neomink-install-", "", destination.parentDir)
  defer: removeDir(stage)
  let payload = stage / "bundle"
  createDir(payload)
  for name in launcherFiles:
    copyPayloadFile(source / name, payload / name)
  for name in ["motor", "Linux"]:
    copyTree(source / name, payload / name)
  validateInstallSource(payload)
  writeReceipts(payload, version)
  if publishDirectory(payload.cstring, destination.cstring) != 0:
    raiseOSError(osLastError(), destination)

proc desktopExec(path: string): string =
  if path.find({'\x00'..'\x1f', '\x7f'}) >= 0:
    refuse("Unsupported characters in the NeoMink command path.")
  var escaped = ""
  for ch in path:
    case ch
    of '%': escaped.add("%%")
    of '\\', '"', '$', '`':
      escaped.add('\\')
      escaped.add(ch)
    else: escaped.add(ch)
  # Desktop entry string unescaping precedes parsing the Exec command line.
  "\"" & escaped.replace("\\", "\\\\") & "\""

proc registerDesktop(destination, data, entry: string) =
  putFile(destination / "Linux/neomink.xml", data / "mime/packages/neomink.xml")
  let theme = data / "icons/hicolor"
  for index, name in iconNames:
    let category = if index == 0: "apps" else: "mimetypes"
    for size in iconSizes:
      putFile(destination / "Linux" / (name & "-" & $size & ".png"),
        theme / ($size & "x" & $size) / category / (name & ".png"))
  putText(entry, data / "applications" / appId)

proc refresh(command: string; args: openArray[string]) =
  let tool = findExe(command)
  if tool.len == 0: return
  try:
    let process = startProcess(absolutePath(tool), args = args, options = {poParentStreams})
    defer: process.close()
    let status = process.waitForExit(10000)
    if status != 0: refuse("Exit status " & $status)
  except CatchableError as err:
    stderr.writeLine("NeoMink: desktop integration warning (" & command & "): " & err.msg)

proc install*(source: string) =
  let dispatcherSource = source / "NeoMink-Dispatch"
  if not executable(dispatcherSource) or not managedDispatcher(dispatcherSource):
    refuse("Missing NeoMink dispatcher executable: " & dispatcherSource)
  validateInstallSource(source)
  let version = reportedVersion(source)
  let home = getHomeDir()
  if not home.isAbsolute(): refuse("NeoMink requires an absolute home directory.")
  let xdgData = getEnv("XDG_DATA_HOME")
  let data = if xdgData.isAbsolute(): xdgData else: home / ".local/share"
  let command = home / ".local/bin/mink"
  let legacyCommand = home / ".local/bin/neomink"
  let entry = "[Desktop Entry]\nType=Application\nName=NeoMink\nExec=" & desktopExec(command) &
    " --workspace %f\nIcon=neomink-app-008\nTerminal=false\nStartupWMClass=neomink\n" &
    "Categories=Development;\nMimeType=" & mime & ";\n"
  createDir(data / "neomink")
  let root = expandFilename(data / "neomink")
  let lock = openPrivateFile(root / ".install.lock", lock = true)
  if lock < 0: refuse("Could not lock the NeoMink installation: " & root)
  defer: discard posix.close(lock)

  discard managedVersion(command, root, allowDispatcher = true)
  discard managedVersion(legacyCommand, root, allowDispatcher = true)
  discard managedVersion(root / "current", root)
  let dispatcher = root / "dispatch"
  if mode(dispatcher) != 0 and not managedDispatcher(dispatcher, allowLegacy = true):
    refuse("Not a managed NeoMink dispatcher: " & dispatcher)
  let destination = root / version
  installRuntime(source, destination, version)
  registerDesktop(destination, data, entry)
  putFile(dispatcherSource, dispatcher)
  discard managedVersion(command, root, allowDispatcher = true)
  discard managedVersion(legacyCommand, root, allowDispatcher = true)
  replaceLink(command, dispatcher)
  replaceLink(legacyCommand, dispatcher)
  discard activateRuntime(root, version)

  refresh("gtk-update-icon-cache", ["--force", "--ignore-theme-index", data / "icons/hicolor"])
  refresh("update-desktop-database", [data / "applications"])
  refresh("update-mime-database", [data / "mime"])
  refresh("xdg-mime", ["default", appId, mime])
  echo "NeoMink ", version, " installed in ", destination
  echo "Command: ", command
