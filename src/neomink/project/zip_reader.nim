import std/[algorithm, strutils]
import ./package_format

{.compile: "package_zlib.c".}
{.passL: "-Wl,-l:libz.so.1".}
proc decodeEntry(input, output: File; capture: pointer; compression: cint;
                 compressed, expanded, crc: uint32): cint
  {.importc: "neomink_decode_entry", cdecl.}
proc flushOutput(output: File): cint {.importc: "fflush", cdecl, header: "<stdio.h>".}

type
  ZipEntry* = object
    name*: string
    compression*: int
    flags: int
    compressed*, expanded*, mode*: uint32
    crc: uint32
    header, data, finish: int
  ZipDirectory* = tuple[first, finish, shift, count, prefixSize: int]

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

proc archiveDirectory*(input: File; size, entryLimit: int; allowPackagePrefix: bool): ZipDirectory =
  let prefix = readAt(input, 0, 8, size)
  let prefixSize =
    if allowPackagePrefix and prefix in [packageMagic, "NFAPP015", "NEOPRJ14", "NFGAME08"]: 8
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
    if count notin 1..entryLimit or u16(tail, offset + 4) != 0 or
        u16(tail, offset + 6) != 0 or u16(tail, offset + 8) != count:
      reject("Package has an unsupported ZIP directory.")
    let finish = start + offset
    let first = finish - int(u32(tail, offset + 12))
    let shift = first - int(u32(tail, offset + 16))
    if first < prefixSize or shift notin [0, prefixSize]:
      reject("Invalid ZIP directory location.")
    return (first, finish, shift, count, prefixSize)
  reject("ZIP directory was not found.")

proc localRecord(input: File; entry: var ZipEntry; limit: int) =
  let header = readAt(input, entry.header, 30, limit)
  let name = entry.name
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

proc readEntry*(input: File; directory: ZipDirectory; position: var int;
                nameLimit, allowedFlags: int; methods: set[uint8]): ZipEntry =
  let header = readAt(input, position, 46, directory.finish)
  let length = u16(header, 28)
  let flags = u16(header, 8)
  let compression = u16(header, 10)
  if not header.startsWith(centralSignature) or length notin 1..nameLimit or
      (flags and not allowedFlags) != 0 or compression > 255 or
      uint8(compression) notin methods or u16(header, 34) != 0:
    reject("Archive contains an unsupported ZIP entry.")
  result = ZipEntry(
    name: readAt(input, position + 46, length, directory.finish),
    compression: compression, flags: flags, crc: u32(header, 16),
    compressed: u32(header, 20), expanded: u32(header, 24), mode: u32(header, 38) shr 16,
    header: int(u32(header, 42)) + directory.shift)
  if result.header < directory.prefixSize: reject("Invalid ZIP local header location.")
  position += 46 + length + u16(header, 30) + u16(header, 32)
  input.localRecord(result, directory.first)

proc checkEntryRanges*(entries: var seq[ZipEntry]; position: int; directory: ZipDirectory) =
  if position != directory.finish:
    reject("ZIP directory size does not match its entries.")
  entries.sort(proc (a, b: ZipEntry): int = cmp(a.header, b.header))
  var finish = 0
  for entry in entries:
    if entry.header < finish: reject("ZIP entries overlap.")
    finish = entry.finish

proc copyZipEntry*(input: File; entry: ZipEntry; output: File = nil; capture: pointer = nil) =
  input.setFilePos(entry.data)
  if decodeEntry(input, output, capture, cint(entry.compression), entry.compressed,
                 entry.expanded, entry.crc) == 0:
    reject("Could not decode " & entry.name & " or its CRC does not match.")
  if not output.isNil and flushOutput(output) != 0:
    reject("Could not write " & entry.name)
