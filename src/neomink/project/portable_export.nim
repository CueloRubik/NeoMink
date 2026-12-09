import std/[algorithm, json, os, posix, strutils, tempfiles, unicode, sequtils]
import ./[application_spec, debian, package_format, package_writer, portable_format, probe, publication, selection, stored_zip]

const
  readme = """NeoMink portable project

Extract the complete archive and open Run-NeoMink. If your extractor drops
executable permissions, run:
    chmod +x Run-NeoMink NeoMink-Desktop NeoMink motor/neomink

The launcher asks before executing the project. Use projects you trust.
This export targets Linux with the same CPU architecture as the bundled runtime.
It requires the host libraries listed in the NeoMink build documentation.
The original project's saved data is not copied. Apps use their usual NeoMink
application state directory on this machine.
"""
  exportUsage* = "Usage: neomink export <folder|main.nim|file.mink> -o <new-file.zip>"

proc openDirectory(path: string): cint =
  result = openRoot(path.cstring)
  if result < 0: raiseOSError(osLastError(), path)

proc fileEntry(root: cint; name: string; limit: int): StoredEntry =
  let fd = openAsset(root, name)
  defer: discard posix.close(fd)
  var data: Stat
  if fstat(fd, data) != 0 or not S_ISREG(data.st_mode) or data.st_size < 0:
    reject("Expected a regular file: " & name)
  if data.st_size > limit:
    reject("File exceeds " & $(limit div (1024 * 1024)) & " MiB: " & name)
  StoredEntry(root: root, name: name, size: uint32(data.st_size), executable: name in executableFiles)

proc runtimeEntries(bundle: string; root: cint): seq[StoredEntry] =
  var pending = @["motor", "Linux"]
  var visited = bundleFiles.len
  for name in bundleFiles:
    result.add(fileEntry(root, name, archiveLimit))
  while pending.len != 0:
    let directory = pending.pop()
    if symlinkExists(bundle / directory):
      reject("The runtime bundle contains a symbolic link.")
    for kind, leaf in walkDir(bundle / directory, relative = true, checkDir = true):
      inc visited
      if visited > runtimeEntryLimit:
        reject("The runtime bundle has too many entries.")
      let name = directory & "/" & leaf
      if name.len > 1024 or name.count('/') >= 32 or validateUtf8(name) != -1 or
          name.contains('\\') or name.find({'\x00'..'\x1f', '\x7f'}) >= 0:
        reject("Portable export contains an invalid file path.")
      case kind
      of pcDir: pending.add(name)
      of pcFile: result.add(fileEntry(root, name, archiveLimit))
      else: reject("The runtime bundle contains a symbolic link.")
  for name in runtimeFiles:
    discard fileEntry(root, name, archiveLimit)
  result.sort(proc (a, b: StoredEntry): int = cmp(a.name, b.name))

proc snapshotPackage(path, snapshot: string) =
  let root = openDirectory(path.parentDir)
  defer: discard posix.close(root)
  let entry = fileEntry(root, path.extractFilename, maxArchive)
  let output = open(snapshot, fmWrite)
  defer: output.close()
  discard copyEntry(entry, output)

proc copyFiles(entries: openArray[StoredEntry]; destination: string) =
  var size: int64
  for entry in entries:
    size += int64(entry.size)
    if size > archiveLimit: reject("Application exceeds 512 MiB.")
    let target = destination / entry.name
    createDir(target.parentDir)
    let output = open(target, fmWrite)
    try:
      discard copyEntry(entry, output)
      output.flushFile()
    finally:
      output.close()
    var permissions = {fpUserRead, fpUserWrite, fpGroupRead, fpOthersRead}
    if entry.executable:
      permissions = permissions + {fpUserExec, fpGroupExec, fpOthersExec}
    setFilePermissions(target, permissions)

proc readIcon(path: string): string =
  let root = openDirectory(expandFilename(path.parentDir))
  defer: discard posix.close(root)
  let entry = fileEntry(root, path.extractFilename, applicationIconLimit)
  let fd = openAsset(root, entry.name)
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    reject("Could not read the application icon.")
  defer: input.close()
  result = newString(applicationIconLimit + 1)
  result.setLen(input.readBuffer(addr result[0], result.len))
  validateApplicationIcon(result)

proc writePortable*(source, destination, bundlePath, version: string;
                    build: BuildArguments = BuildArguments()): string =
  let application = build.source.len != 0
  let selected = locateProject(source)
  if selected.kind == missingSource:
    reject("Open main.nim, a folder containing it, or a .mink package.")
  let folder = selected.kind == folderSource
  let path = expandFilename(selected.path)
  let absolute = absolutePath(expandTilde(destination))
  let parent = expandFilename(absolute.parentDir)
  let target = parent / absolute.extractFilename
  if fileExists(target) or dirExists(target) or symlinkExists(target):
    reject(if application: "Build destination already exists." else: "Export destination already exists.")
  if folder and target.isRelativeTo(path):
    reject(if application: "Build destination must be outside the project folder."
           else: "Export destination must be outside the project folder.")

  let bundle = expandFilename(bundlePath)
  let runtimeRoot = openDirectory(bundle)
  defer: discard posix.close(runtimeRoot)
  var entries = runtimeEntries(bundle, runtimeRoot)

  let staged = createTempDir(".neomink-export-", "", parent)
  defer: removeDir(staged)
  createDir(staged / "project")
  let extension = if folder: ".mink" else: selected.path.splitFile.ext
  let packageName = "project/project" & extension
  let snapshot = staged / packageName
  if folder: discard packProject(path, snapshot)
  else: snapshotPackage(path, snapshot)

  let report = checkProject(snapshot)
  if not report["ok"].getBool(): reject(report["diagnostic"].getStr())
  let metadata = %*{"format": 1, "runtimeVersion": version, "project": report["project"],
                    "package": packageName, "packageSha256": packageDigest(snapshot)}
  var spec: ApplicationSpec
  if application:
    let label = if folder: selected.path.extractFilename else: selected.path.splitFile.name
    spec = chooseApplication(build.application, report["project"], label)
    metadata["format"] = %2
    metadata["application"] = %*{"name": spec.name, "id": spec.id}
    let icon = if build.icon.len != 0: absolutePath(expandTilde(build.icon))
               else: bundle / "Linux/neomink-app-008-128.png"
    createDir(staged / "Linux")
    writeFile(staged / applicationIcon, readIcon(icon))
    # A previous application bundle may already carry its own branding file.
    entries.keepItIf(it.name != applicationIcon)
  let encoded = metadata.pretty() & "\n"
  if encoded.len > metadataLimit: reject("Portable export metadata exceeds 64 KiB.")
  writeFile(staged / "export.json", encoded)
  let instructions =
    if application: spec.name & "\n\nOpen Run-NeoMink to start the app. Only run software you trust.\n" &
      "The included NeoMink runtime requires the compatible Linux system libraries.\n"
    else: readme
  writeFile(staged / "README.txt", instructions & "\nTo inspect the package:\n    ./NeoMink-Desktop check " & packageName & "\n")
  writeFile(staged / "Run-NeoMink", if application: applicationLauncher() else: launcherScript(packageName))
  let stagedRoot = openDirectory(staged)
  defer: discard posix.close(stagedRoot)
  for name in @portableFiles & @[packageName]:
    entries.add(fileEntry(stagedRoot, name, maxArchive))
  if application: entries.add(fileEntry(stagedRoot, applicationIcon, applicationIconLimit))
  if application and build.deb:
    writeDebian(entries, spec, build.version, staged, target)
  elif application and target.splitFile.ext.toLowerAscii() != ".zip":
    let payload = staged / "output"
    copyFiles(entries, payload)
    if publishDirectory(payload.cstring, target.cstring) != 0:
      let error = osLastError()
      if error == OSErrorCode(EEXIST): reject("Build destination already exists.")
      raiseOSError(error, target)
  else:
    publishArchive(entries, target, "", archiveLimit, utf8 = true)
  absolute
