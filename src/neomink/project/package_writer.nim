import std/[algorithm, os, posix]
import ./[package_format, stored_zip]

proc inventory(root: string): seq[StoredEntry] =
  var pending = @[""]
  var paths: PackagePaths
  var size: int64
  while pending.len != 0:
    let directory = pending.pop()
    for kind, leaf in walkDir(root / directory, relative = true, checkDir = true):
      if kind == pcDir and leaf in [".git", ".vscode"]: continue
      let name = if directory.len == 0: leaf else: directory & "/" & leaf
      paths.registerPath(name, kind == pcDir)
      case kind
      of pcDir:
        pending.add(name)
      of pcFile:
        let length = getFileSize(root / name)
        if length < 0 or length > maxFile: reject("Package file exceeds 64 MiB.")
        size += length
        if size > maxArchive: reject("Package exceeds 256 MiB.")
        result.add(StoredEntry(name: name, size: uint32(length)))
      else:
        reject("Only regular files and directories can be packaged.")
  paths.requireMain()
  result.sort(proc (a, b: StoredEntry): int = cmp(a.name, b.name))

proc inspectProjectFolder*(root: string; manifestLimit: int): ProjectContents =
  let entries = inventory(root)
  result.count = entries.len
  for candidate in manifestNames:
    for entry in entries:
      if entry.name != candidate: continue
      result.manifestName = candidate
      let rootFd = openRoot(root.cstring)
      if rootFd < 0: raiseOSError(osLastError(), root)
      defer: discard posix.close(rootFd)
      let fd = openAsset(rootFd, candidate)
      var input: File
      if not input.open(FileHandle(fd), fmRead):
        discard posix.close(fd)
        reject("Could not open the project manifest.")
      defer: input.close()
      var metadata: Stat
      if fstat(fd, metadata) != 0 or not S_ISREG(metadata.st_mode) or metadata.st_size < 0:
        reject("Project manifest must be a regular file.")
      result.manifestOversized = metadata.st_size > manifestLimit
      if not result.manifestOversized:
        result.manifest = newString(manifestLimit + 1)
        let length = input.readBuffer(addr result.manifest[0], result.manifest.len)
        result.manifestOversized = length > manifestLimit
        result.manifest.setLen(if result.manifestOversized: 0 else: length)
      return

proc packProject*(source: string; destination = ""): string =
  let selected = absolutePath(expandTilde(source))
  let folder =
    if dirExists(selected): selected
    elif selected.extractFilename == "main.nim" and fileExists(selected): selected.parentDir
    else: reject("Pack expects a project folder or its main.nim.")
  let root = expandFilename(folder)
  let current = getCurrentDir()
  result =
    if destination.len != 0: expandTilde(destination)
    else: (if current.isRelativeTo(root): root.parentDir else: current) / (root.extractFilename & ".mink")
  let absolute = absolutePath(result)
  if absolute.splitFile.ext != ".mink":
    reject("Output must end in .mink.")
  let parent = expandFilename(absolute.parentDir)
  let target = parent / absolute.extractFilename
  if target.isRelativeTo(root):
    reject("Output must be outside the project folder.")
  if fileExists(target) or dirExists(target) or symlinkExists(target):
    reject("The destination already exists.")

  let rootFd = openRoot(root.cstring)
  if rootFd < 0: raiseOSError(osLastError(), root)
  defer: discard posix.close(rootFd)
  var entries = inventory(root)
  for entry in entries.mitems: entry.root = rootFd
  publishArchive(entries, target, packageMagic, maxArchive)
