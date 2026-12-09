import std/[algorithm, os, posix, sets, strutils]
import ./[application_spec, package_format, portable_format, stored_zip]

type
  TarEntry = object
    path, contents: string
    asset: StoredEntry
    fromFile, directory: bool

const
  blockSize = 512
  ubuntuDepends = "libc6 (>= 2.39), zlib1g, libfontconfig1, libcairo2, " &
                  "libpango-1.0-0, libpangocairo-1.0-0, librsvg2-2, libglib2.0-0t64"

proc flushOutput(output: File): cint {.importc: "fflush", header: "<stdio.h>".}

proc entrySize(entry: TarEntry): int64 =
  if entry.fromFile: int64(entry.asset.size) else: int64(entry.contents.len)

proc padding(size, boundary: int64): int =
  int((boundary - size mod boundary) mod boundary)

proc field(header: var string; start, width: int; value: string) =
  if value.len > width: reject("Debian archive header field exceeds its limit.")
  for i, ch in value: header[start + i] = ch

proc octal(header: var string; start, width: int; value: int64) =
  header.field(start, width - 1, toOct(value, width - 1))

proc tarHeader(entry: TarEntry): string =
  result = repeat('\0', blockSize)
  let path = entry.path
  if path.len <= 100:
    result.field(0, 100, path)
  else:
    var split = path.rfind('/')
    while split > 155:
      split = path.rfind('/', 0, split - 1)
    if split < 1 or path.len - split - 1 > 100:
      reject("Path is too long for the Debian archive: " & path)
    result.field(0, 100, path[split + 1..^1])
    result.field(345, 155, path[0..<split])
  result.octal(100, 8, if entry.asset.executable or entry.directory: 0o755 else: 0o644)
  result.octal(108, 8, 0)
  result.octal(116, 8, 0)
  result.octal(124, 12, entry.entrySize())
  result.octal(136, 12, 0)
  result.field(148, 8, "        ")
  result[156] = if entry.directory: '5' else: '0'
  result.field(257, 6, "ustar\0")
  result.field(263, 2, "00")
  result.field(265, 32, "root")
  result.field(297, 32, "root")
  var checksum = 0
  for ch in result: checksum += ord(ch)
  result.field(148, 8, toOct(checksum, 6) & "\0 ")

proc arHeader(output: File; name: string; size: int64) =
  output.write(alignLeft(name, 16), alignLeft("0", 12), alignLeft("0", 6),
               alignLeft("0", 6), alignLeft("100644", 8), alignLeft($size, 10), "`\n")

proc writeTarMember(output: File; name: string; entries: openArray[TarEntry]) =
  var length: int64 = 2 * blockSize
  for entry in entries:
    let size = entry.entrySize()
    length += blockSize + size + padding(size, blockSize)
  output.arHeader(name, length)
  for entry in entries:
    output.write(entry.tarHeader())
    if entry.fromFile: discard copyEntry(entry.asset, output)
    else: output.write(entry.contents)
    output.write(repeat('\0', padding(entry.entrySize(), blockSize)))
  output.write(repeat('\0', 2 * blockSize))

proc collectDirectories(entries: var seq[TarEntry]) =
  var seen = initHashSet[string]()
  var directories: seq[TarEntry]
  for entry in entries:
    var path = entry.path
    var index = path.rfind('/')
    while index > 0:
      path.setLen(index)
      if seen.containsOrIncl(path): break
      directories.add(TarEntry(path: path, directory: true))
      index = path.rfind('/')
  entries.add(directories)
  entries.sort(proc (left, right: TarEntry): int = cmp(left.path, right.path))

proc checkArchitecture(root: cint) =
  let fd = openAsset(root, "motor/neomink")
  var input: File
  if not input.open(FileHandle(fd), fmRead):
    discard posix.close(fd)
    reject("Could not inspect the bundled engine architecture.")
  defer: input.close()
  var elf = newString(20)
  if input.readBuffer(addr elf[0], elf.len) != elf.len or
      not elf.startsWith("\x7fELF\x02\x01\x01") or elf[18] != '\x3e' or elf[19] != '\0':
    reject("Debian output requires an amd64 Linux runtime.")

proc debianVersion(value: string): string =
  result = if value.len == 0: "1.0.0" else: value
  if result.len > 80 or result[0] notin Digits or
      result.find(AllChars - (Letters + Digits + {'.', '+', '~', '-'})) >= 0 or
      result.endsWith("-"):
    reject("Invalid Debian package version. Use a version such as 1.2.0 or 1.2.0~beta.1.")

proc writeDebian*(entries: openArray[StoredEntry]; application: ApplicationSpec;
                  requestedVersion, staged, target: string) =
  if application.name.strip().len == 0: reject("A Debian application needs a visible name.")
  let package = "neomink-" & application.id
  let version = debianVersion(requestedVersion)
  let prefix = "opt/" & package & "/"
  let executable = "/usr/bin/" & package
  var data: seq[TarEntry]
  var installedSize: int64
  var icon: StoredEntry
  for entry in entries:
    if entry.name == "motor/neomink": checkArchitecture(entry.root)
    if entry.name == applicationIcon: icon = entry
    installedSize += int64(entry.size)
    if installedSize > archiveLimit: reject("Application exceeds 512 MiB.")
    data.add(TarEntry(path: prefix & entry.name, asset: entry, fromFile: true))
  if icon.size == 0: reject("Missing application icon.")
  data.add(TarEntry(path: "usr/share/pixmaps/" & package & ".png", asset: icon, fromFile: true))
  data.add(TarEntry(path: executable[1..^1], asset: StoredEntry(executable: true),
    contents: "#!/bin/sh\nexec \"/" & prefix & "Run-NeoMink\" \"$@\"\n"))
  data.add(TarEntry(path: "usr/share/applications/" & package & ".desktop",
    contents: "[Desktop Entry]\nType=Application\nName=" & application.name.replace("\\", "\\\\") &
      "\nExec=" & executable & "\nIcon=" & package & "\nStartupWMClass=" & package &
      "\nTerminal=false\nCategories=Utility;\n"))
  installedSize += int64(icon.size)
  for entry in data:
    if not entry.fromFile: installedSize += entry.entrySize()
  data.collectDirectories()

  let control = TarEntry(path: "control", contents:
    "Package: " & package & "\nVersion: " & version &
    "\nArchitecture: amd64\nSection: utils\nPriority: optional\n" &
    "Maintainer: NeoMink local package <maintainer@localhost>\n" &
    "Installed-Size: " & $((installedSize + 1023) div 1024) & "\n" &
    "Depends: " & ubuntuDepends & "\nDescription: " & application.name &
    "\n Desktop application with its bundled NeoMink runtime.\n")

  let archive = staged / "application.deb"
  let output = open(archive, fmWrite)
  try:
    output.write("!<arch>\n")
    output.arHeader("debian-binary", 4)
    output.write("2.0\n")
    output.writeTarMember("control.tar", [control])
    output.writeTarMember("data.tar", data)
    if flushOutput(output) != 0 or fsync(cint(output.getFileHandle())) != 0:
      raiseOSError(osLastError(), archive)
  finally:
    output.close()
  setFilePermissions(archive, {fpUserRead, fpUserWrite, fpGroupRead, fpOthersRead})
  if posix.link(archive.cstring, target.cstring) != 0:
    raiseOSError(osLastError(), target)
