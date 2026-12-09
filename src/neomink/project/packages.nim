import std/[os, posix, strutils]
import ./[package_format, zip_reader]

export PackageError

const
  extensions = [".mink", ".nfapp", ".nfp", ".nfgame"]

proc isPackagePath*(path: string): bool =
  path.splitFile.ext in extensions

proc directoryEntries(input: File; size: int): seq[ZipEntry] =
  let directory = archiveDirectory(input, size, maxFiles, allowPackagePrefix = true)
  var paths: PackagePaths
  var position = directory.first
  var expanded = 0
  for index in 0..<directory.count:
    # Deflate options, data descriptors and the UTF-8 flag.
    let entry = readEntry(input, directory, position, 241, 0x080e, {0'u8, 8'u8})
    let isDirectory = entry.name.endsWith("/")
    let kind = entry.mode and 0xf000
    if kind != 0 and kind != (if isDirectory: 0x4000'u32 else: 0x8000'u32):
      reject("Package contains a link or special file.")
    let name = if isDirectory: entry.name[0..^2] else: entry.name
    if name.len > 240 or entry.expanded > maxFile.uint32 or
        entry.compressed > maxArchive.uint32 or (isDirectory and entry.expanded != 0) or
        (entry.compression == 0 and entry.compressed != entry.expanded):
      reject("Package entry exceeds its limits or has inconsistent sizes.")
    expanded += int(entry.expanded)
    if expanded > maxArchive: reject("Package exceeds 256 MiB after extraction.")
    paths.registerPath(name, isDirectory)
    result.add(entry)
  paths.requireMain()
  result.checkEntryRanges(position, directory)

proc readPackage(source: string; root = ""; manifestLimit = -1): ProjectContents =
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

  let entries = directoryEntries(input, int(metadata.st_size))
  if manifestLimit >= 0:
    block chooseManifest:
      for candidate in manifestNames:
        for entry in entries:
          if entry.name == candidate:
            result.manifestName = candidate
            result.manifestOversized = entry.expanded > uint32(manifestLimit)
            if not result.manifestOversized:
              result.manifest = newString(int(entry.expanded))
            break chooseManifest

  for entry in entries:
    let isDirectory = entry.name.endsWith("/")
    var output: File
    if root.len != 0:
      let target = root / entry.name
      if isDirectory:
        createDir(target)
      else:
        createDir(target.parentDir)
        if not output.open(target, fmWrite):
          reject("Could not extract " & entry.name)
    try:
      let capture = if entry.name == result.manifestName and result.manifest.len != 0:
                      addr result.manifest[0]
                    else: nil
      input.copyZipEntry(entry, output, capture)
    finally:
      if not output.isNil: output.close()
    if not isDirectory: inc result.count

proc verifyPackage*(source: string): int =
  readPackage(source).count

proc inspectPackage*(source: string; manifestLimit: int): ProjectContents =
  readPackage(source, manifestLimit = manifestLimit)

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
