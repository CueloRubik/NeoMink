import std/[algorithm, os, posix, sets, strutils, tables]

{.compile: "package_zlib.c".}
{.passL: "-Wl,-l:libz.so.1".}
proc decodeEntry(input, output: File; compression: cint;
                 compressed, expanded, crc: uint32): cint
  {.importc: "neomink_decode_entry", cdecl.}
proc flushOutput(output: File): cint {.importc: "fflush", cdecl, header: "<stdio.h>".}

type
  PackageError* = object of CatchableError
  ZipEntry = object
    name: string
    directory: bool
    compression, flags: int
    compressed, expanded, crc: uint32
    header, data, finish: int
  FileShape = tuple[name: string, directory: bool]
  Directory = tuple[first, finish, shift, count, prefixSize: int]

const
  maxArchive = 256 * 1024 * 1024
  maxFile = 64 * 1024 * 1024
  maxFiles = 4096
  localSignature = "PK\x03\x04"
  centralSignature = "PK\x01\x02"
  endSignature = "PK\x05\x06"
  extensions = [".mink", ".nfapp", ".nfp", ".nfgame"]

proc isPackagePath*(path: string): bool =
  path.splitFile.ext in extensions

proc reject(message: string) {.noreturn.} =
  raise newException(PackageError, message)

proc readAt(input: File; position, length, limit: int): string =
  if position < 0 or length < 0 or position > limit or length > limit - position:
    reject("Package data is outside the archive.")
  result = newString(length)
  if length != 0:
    input.setFilePos(position)
    if input.readBuffer(addr result[0], length) != length:
      reject("Package ended unexpectedly.")

proc u16(data: string; offset: int): int =
  ord(data[offset]) or (ord(data[offset + 1]) shl 8)

proc u32(data: string; offset: int): uint32 =
  uint32(u16(data, offset)) or (uint32(u16(data, offset + 2)) shl 16)

proc archiveDirectory(input: File; size: int): Directory =
  let prefix = readAt(input, 0, 8, size)
  let prefixSize =
    if prefix in ["NEOMINK1", "NFAPP015", "NEOPRJ14", "NFGAME08"]: 8
    elif prefix.startsWith(localSignature): 0
    else: reject("Invalid NeoMink package signature.")
  # The final record is followed only by its optional ZIP comment.
  let start = max(0, size - 65_557)
  let tail = readAt(input, start, size - start, size)
  for offset in countdown(tail.len - 22, 0):
    if tail[offset] != 'P' or tail[offset..<offset + 4] != endSignature or
        offset + 22 + u16(tail, offset + 20) != tail.len:
      continue

    let count = u16(tail, offset + 10)
    if count notin 1..maxFiles or u16(tail, offset + 4) != 0 or
        u16(tail, offset + 6) != 0 or u16(tail, offset + 8) != count:
      reject("Package has an unsupported ZIP directory.")
    let finish = start + offset
    let first = finish - int(u32(tail, offset + 12))
    let shift = first - int(u32(tail, offset + 16))
    if first < prefixSize or shift notin [0, prefixSize]:
      reject("Invalid ZIP directory location.")
    return (first, finish, shift, count, prefixSize)
  reject("ZIP directory was not found.")

proc registerPath(entry: ZipEntry; seen: var HashSet[string];
                  layout: var Table[string, FileShape]) =
  const start = {'a'..'z', 'A'..'Z', '0'..'9', '_'}
  const rest = start + {'.', '-'}
  let parts = entry.name.split('/')
  if parts.len > 32: reject("Package path is too deep.")
  let key = entry.name.toLowerAscii()
  if key in seen: reject("Package contains duplicate paths.")
  seen.incl(key)
  var path = ""
  for index, part in parts:
    if part.len notin 1..63 or part[0] notin start:
      reject("Package contains an unsupported path.")
    for ch in part:
      if ch notin rest: reject("Package contains an unsupported path.")
    if index != 0: path.add('/')
    path.add(part)
    let shape: FileShape = (path, index < parts.high or entry.directory)
    if layout.mgetOrPut(path.toLowerAscii(), shape) != shape:
      reject("Package contains conflicting paths.")

proc localRecord(input: File; entry: var ZipEntry; limit: int) =
  let header = readAt(input, entry.header, 30, limit)
  let name = if entry.directory: entry.name & "/" else: entry.name
  let descriptor = (entry.flags and 8) != 0
  if not header.startsWith(localSignature) or u16(header, 6) != entry.flags or
      u16(header, 8) != entry.compression or u16(header, 26) != name.len or
      readAt(input, entry.header + 30, name.len, limit) != name:
    reject("ZIP entry does not match its local header.")
  for (offset, expected) in [(14, entry.crc), (18, entry.compressed), (22, entry.expanded)]:
    let value = u32(header, offset)
    if value != expected and (not descriptor or value != 0):
      reject("ZIP entry has inconsistent sizes or CRC.")
  entry.data = entry.header + 30 + name.len + u16(header, 28)
  entry.finish = entry.data + int(entry.compressed)
  if entry.finish > limit:
    reject("ZIP entry overlaps the central directory.")
  if descriptor:
    let available = min(16, limit - entry.finish)
    let data = readAt(input, entry.finish, available, limit)
    for offset in [4, 0]:
      if available >= offset + 12 and (offset == 0 or u32(data, 0) == 0x08074b50'u32) and
          u32(data, offset) == entry.crc and u32(data, offset + 4) == entry.compressed and
          u32(data, offset + 8) == entry.expanded:
        entry.finish += offset + 12
        return
    reject("ZIP entry has an invalid data descriptor.")

proc directoryEntries(input: File; size: int): seq[ZipEntry] =
  let directory = archiveDirectory(input, size)
  var seen = initHashSet[string]()
  var layout = initTable[string, FileShape]()
  var position = directory.first
  var expanded = 0
  for index in 0..<directory.count:
    let header = readAt(input, position, 46, directory.finish)
    let length = u16(header, 28)
    let flags = u16(header, 8)
    let compression = u16(header, 10)
    # Only deflate options, descriptors and the UTF-8 flag are supported.
    if not header.startsWith(centralSignature) or length notin 1..241 or
        (flags and not 0x080e) != 0 or compression notin [0, 8] or u16(header, 34) != 0:
      reject("Package contains an unsupported ZIP entry.")
    let rawName = readAt(input, position + 46, length, directory.finish)
    let isDirectory = rawName.endsWith("/")
    let kind = (u32(header, 38) shr 16) and 0xf000
    if kind != 0 and kind != (if isDirectory: 0x4000'u32 else: 0x8000'u32):
      reject("Package contains a link or special file.")
    var entry = ZipEntry(
      name: (if isDirectory: rawName[0..^2] else: rawName), directory: isDirectory,
      compression: compression, flags: flags, crc: u32(header, 16),
      compressed: u32(header, 20), expanded: u32(header, 24),
      header: int(u32(header, 42)) + directory.shift)
    if entry.name.len > 240 or entry.expanded > maxFile.uint32 or
        entry.compressed > maxArchive.uint32 or (isDirectory and entry.expanded != 0) or
        (compression == 0 and entry.compressed != entry.expanded):
      reject("Package entry exceeds its limits or has inconsistent sizes.")
    expanded += int(entry.expanded)
    if expanded > maxArchive: reject("Package exceeds 256 MiB after extraction.")
    entry.registerPath(seen, layout)
    if entry.header < directory.prefixSize: reject("Invalid ZIP local header location.")
    input.localRecord(entry, directory.first)
    result.add(entry)
    position += 46 + length + u16(header, 30) + u16(header, 32)
  if position != directory.finish:
    reject("ZIP directory size does not match its entries.")
  if layout.getOrDefault("main.nim") != ("main.nim", false):
    reject("Package must contain main.nim at its root.")

  result.sort(proc (a, b: ZipEntry): int = cmp(a.header, b.header))
  var finish = 0
  for entry in result:
    if entry.header < finish: reject("ZIP entries overlap.")
    finish = entry.finish

proc readPackage(source: string; root = ""): int =
  let fd = posix.open(source.cstring, O_RDONLY or O_NONBLOCK or O_CLOEXEC)
  if fd < 0: raiseOSError(osLastError(), source)
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    reject("Could not open the package.")
  defer: input.close()
  var metadata: Stat
  if fstat(fd, metadata) != 0 or not S_ISREG(metadata.st_mode):
    reject("Package must be a regular file.")
  if metadata.st_size < 0 or metadata.st_size > maxArchive:
    reject("Package exceeds 256 MiB.")

  for entry in directoryEntries(input, int(metadata.st_size)):
    var output: File
    if root.len != 0:
      let target = root / entry.name
      if entry.directory:
        createDir(target)
      else:
        createDir(target.parentDir)
        if not output.open(target, fmWrite):
          reject("Could not extract " & entry.name)
    try:
      input.setFilePos(entry.data)
      if decodeEntry(input, output, cint(entry.compression), entry.compressed, entry.expanded, entry.crc) == 0:
        reject("Could not decode " & entry.name & " or its CRC does not match.")
      if not output.isNil and flushOutput(output) != 0:
        reject("Could not write " & entry.name)
    finally:
      if not output.isNil: output.close()
    if not entry.directory: inc result

proc verifyPackage*(source: string): int =
  readPackage(source)

proc cleanupPackage*(root: string) =
  try:
    removeDir(root)
  except OSError as err:
    stderr.writeLine("NeoMink could not remove temporary project files. " & err.msg)

proc unpackPackage*(source: string): string =
  var root = getTempDir() / "neomink-package-XXXXXX"
  if mkdtemp(cast[cstring](addr root[0])) == nil:
    raiseOSError(osLastError(), getTempDir())
  try:
    discard readPackage(source, root)
  except CatchableError:
    cleanupPackage(root)
    raise
  root
