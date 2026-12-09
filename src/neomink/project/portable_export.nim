import std/[algorithm, json, os, osproc, posix, streams, strutils, tempfiles, unicode]
import ./[package_format, package_writer, packages, probe, stored_zip]

const
  archiveLimit = 512 * 1024 * 1024
  runtimeEntryLimit = 8192
  metadataLimit = 64 * 1024
  bundleFiles = ["NeoMink", "NeoMink-Desktop", "neomink_package.py",
                 "neomink_export.py", "neomink_worker.py"]
  runtimeFiles = ["motor/neomink", "motor/lib/libSDL3.so.0",
                  "motor/runtime/nim/system.nim", "motor/runtime/guest/mink.nim",
                  "Linux/neomink-app-008-128.png"]
  executableFiles = ["Run-NeoMink", "NeoMink", "NeoMink-Desktop", "motor/neomink"]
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

proc launcherScript(package: string): string =
  "#!/bin/sh\nset -eu\n" &
    "base=$(CDPATH= cd -- \"$(dirname -- \"$0\")\" && pwd)\n" &
    "exec \"$base/NeoMink-Desktop\" \"$base/" & package & "\"\n"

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

proc packageDigest(snapshot: string): string =
  let executable = findExe("sha256sum")
  if executable.len == 0:
    reject("Portable export requires sha256sum from GNU coreutils.")
  let checksum = startProcess(absolutePath(executable), workingDir = snapshot.parentDir,
    args = ["--", snapshot.extractFilename], options = {poStdErrToStdOut})
  defer: checksum.close()
  let output = checksum.outputStream.readAll()
  if checksum.waitForExit() != 0 or output.len <= 64 or output[64] != ' ' or
      output[0..<64].find(AllChars - {'0'..'9', 'a'..'f'}) >= 0:
    reject("Could not calculate the package SHA-256.")
  output[0..<64]

proc writePortable*(source, destination, bundlePath, version: string): string =
  let selected = absolutePath(expandTilde(source))
  let sourcePath =
    if selected.extractFilename == "main.nim" and fileExists(selected) and
        not symlinkExists(selected): selected.parentDir
    else: selected
  let folder = dirExists(sourcePath)
  if not folder and (not isPackagePath(sourcePath) or not fileExists(sourcePath)):
    reject("Open main.nim, a folder containing it, or a .mink package.")
  let path = expandFilename(sourcePath)
  let absolute = absolutePath(expandTilde(destination))
  let parent = expandFilename(absolute.parentDir)
  let target = parent / absolute.extractFilename
  if fileExists(target) or dirExists(target) or symlinkExists(target):
    reject("Export destination already exists.")
  if folder and target.isRelativeTo(path):
    reject("Export destination must be outside the project folder.")

  let bundle = expandFilename(bundlePath)
  let runtimeRoot = openDirectory(bundle)
  defer: discard posix.close(runtimeRoot)
  var entries = runtimeEntries(bundle, runtimeRoot)

  let staged = createTempDir(".neomink-export-", "", parent)
  defer: removeDir(staged)
  createDir(staged / "project")
  let extension = if folder: ".mink" else: sourcePath.splitFile.ext
  let packageName = "project/project" & extension
  let snapshot = staged / packageName
  if folder: discard packProject(path, snapshot)
  else: snapshotPackage(path, snapshot)

  let report = checkProject(snapshot)
  if not report["ok"].getBool(): reject(report["diagnostic"].getStr())
  let metadata = %*{"format": 1, "runtimeVersion": version, "project": report["project"],
                    "package": packageName, "packageSha256": packageDigest(snapshot)}
  let encoded = metadata.pretty() & "\n"
  if encoded.len > metadataLimit: reject("Portable export metadata exceeds 64 KiB.")
  writeFile(staged / "export.json", encoded)
  writeFile(staged / "README.txt", readme & "\nTo inspect the package:\n    ./NeoMink-Desktop check " & packageName & "\n")
  writeFile(staged / "Run-NeoMink", launcherScript(packageName))
  let stagedRoot = openDirectory(staged)
  defer: discard posix.close(stagedRoot)
  for name in ["README.txt", "Run-NeoMink", "export.json", packageName]:
    entries.add(fileEntry(stagedRoot, name, maxArchive))
  publishArchive(entries, target, "", archiveLimit, utf8 = true)
  absolute
