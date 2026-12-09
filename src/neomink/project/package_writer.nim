import std/[algorithm, os, posix, strutils]
import ./package_format

{.compile: "package_files_linux.c".}
{.passL: "-Wl,-l:libz.so.1".}
proc crc32(previous: culong; buffer: pointer; size: cuint): culong {.importc, cdecl.}
proc openRoot(path: cstring): cint {.importc: "neomink_package_root", cdecl.}
proc openChild(parent: cint; name: cstring; directory: cint): cint
  {.importc: "neomink_package_child", cdecl.}
proc flushOutput(output: File): cint {.importc: "fflush", cdecl, header: "<stdio.h>".}

type
  StoredEntry = object
    name: string
    size, offset, crc: uint32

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

proc writeU16(output: File; value: uint16) =
  output.write(chr(int(value and 255)), chr(int(value shr 8)))

proc writeU32(output: File; value: uint32) =
  output.writeU16(uint16(value and 65_535))
  output.writeU16(uint16(value shr 16))

proc openAsset(root: cint; name: string): cint =
  let parts = name.split('/')
  var parent = root
  defer:
    if parent != root: discard posix.close(parent)
  for index in 0..<parts.high:
    let fd = openChild(parent, parts[index].cstring, 1)
    if fd < 0: raiseOSError(osLastError(), name)
    if parent != root: discard posix.close(parent)
    parent = fd
  result = openChild(parent, parts[^1].cstring, 0)
  if result < 0: raiseOSError(osLastError(), name)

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

proc copyEntry(root: cint; entry: StoredEntry; output: File): uint32 =
  let fd = openAsset(root, entry.name)
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    reject("Could not read " & entry.name)
  defer: input.close()
  var before, after: Stat
  if fstat(fd, before) != 0 or not S_ISREG(before.st_mode) or before.st_size != int64(entry.size):
    reject("File changed during packaging: " & entry.name)
  var remaining = int(entry.size)
  var buffer: array[16_384, byte]
  var checksum = crc32(0, nil, 0)
  while remaining > 0:
    let count = min(remaining, buffer.len)
    if input.readBuffer(addr buffer[0], count) != count:
      reject("File changed during packaging: " & entry.name)
    checksum = crc32(checksum, addr buffer[0], cuint(count))
    if output.writeBuffer(addr buffer[0], count) != count:
      reject("Could not write package data.")
    remaining -= count
  if input.readBuffer(addr buffer[0], 1) != 0 or fstat(fd, after) != 0 or
      after.st_size != before.st_size or after.st_mtim.tv_sec != before.st_mtim.tv_sec or
      after.st_mtim.tv_nsec != before.st_mtim.tv_nsec or
      after.st_ctim.tv_sec != before.st_ctim.tv_sec or after.st_ctim.tv_nsec != before.st_ctim.tv_nsec:
    reject("File changed during packaging: " & entry.name)
  uint32(checksum)

proc writeProperties(output: File; entry: StoredEntry) =
  output.writeU16(20) # Version needed for extraction: 2.0.
  output.writeU16(0)  # Flags.
  output.writeU16(0)  # Stored, uncompressed.
  output.writeU16(0)  # Midnight, fixed DOS timestamp.
  output.writeU16(33) # January 1, 1980.
  output.writeU32(entry.crc)
  output.writeU32(entry.size)
  output.writeU32(entry.size)
  output.writeU16(uint16(entry.name.len))
  output.writeU16(0)  # Extra data length.

proc writeArchive(root: cint; entries: var seq[StoredEntry]; output: File) =
  output.write(packageMagic)
  for entry in entries.mitems:
    entry.offset = uint32(output.getFilePos())
    output.write(localSignature)
    output.writeProperties(entry)
    output.write(entry.name)
    entry.crc = copyEntry(root, entry, output)
    let ending = output.getFilePos()
    output.setFilePos(int64(entry.offset) + 14)
    output.writeU32(entry.crc)
    output.setFilePos(ending)

  let first = uint32(output.getFilePos())
  for entry in entries:
    output.write(centralSignature)
    output.writeU16(0x0314) # UNIX creator, ZIP 2.0.
    output.writeProperties(entry)
    for unused in 0..<3: output.writeU16(0) # Comment length, disk, internal attributes.
    output.writeU32(0x81a40000'u32) # Regular file, mode 0644.
    output.writeU32(entry.offset)
    output.write(entry.name)
  let length = uint32(output.getFilePos()) - first
  output.write(endSignature)
  output.writeU16(0)
  output.writeU16(0)
  output.writeU16(uint16(entries.len))
  output.writeU16(uint16(entries.len))
  output.writeU32(length)
  output.writeU32(first)
  output.writeU16(0)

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
  var archiveSize = int64(packageMagic.len + 22)
  for entry in entries:
    archiveSize += int64(entry.size) + int64(76 + 2 * entry.name.len)
  if archiveSize > maxArchive: reject("Package exceeds 256 MiB.")

  var staged = parent / ".neomink-pack-XXXXXX"
  let fd = mkstemp(cast[cstring](addr staged[0]))
  if fd < 0: raiseOSError(osLastError(), parent)
  defer: discard tryRemoveFile(staged)
  var output: File
  if not output.open(FileHandle(fd), fmWrite):
    discard posix.close(fd)
    reject("Could not open temporary package for writing.")
  try:
    writeArchive(rootFd, entries, output)
    if flushOutput(output) != 0 or fsync(fd) != 0:
      raiseOSError(osLastError(), staged)
  finally:
    output.close()
  if posix.link(staged.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)
